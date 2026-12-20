import AppKit

// MARK: - Tunables

let frameHz = 100.0
// This mic's room noise measured p50 -56 and p90 -53 dBFS. Speech ran -42 to -31.
let floorDbfs: Float = -55
let fullScaleDbfs: Float = -15
// Hold back 50 ms so frames that arrive in 10-40 ms batches still scroll smoothly.
let playoutDelayFrames = 5.0
let historyCapacity = 256
let framesPerBar = 4

let pillSize = NSSize(width: 210, height: 44)
let pillBottomInset: CGFloat = 70
let barWidth: CGFloat = 2
let barPitch: CGFloat = 3.5
let barMaxHeight: CGFloat = 24
let barsLeading: CGFloat = 30
let barsTrailing: CGFloat = 16
let edgeFadeWidth: CGFloat = 14

// MARK: - Data

struct AudioFrame {
    static let byteCount = 16

    let seq: UInt32
    let min: Float
    let max: Float
    let peakDbfs: Float

    init(_ raw: UnsafeRawBufferPointer, at offset: Int) {
        seq = raw.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
        min = raw.loadUnaligned(fromByteOffset: offset + 4, as: Float.self)
        max = raw.loadUnaligned(fromByteOffset: offset + 8, as: Float.self)
        peakDbfs = raw.loadUnaligned(fromByteOffset: offset + 12, as: Float.self)
    }
}

enum DaemonState: String {
    case stopped, idle, recording, transcribing

    static func read(_ path: String) -> DaemonState {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return .stopped }
        return DaemonState(rawValue: text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) ?? .stopped
    }
}

enum PillContent {
    case waveform, shimmer
}

enum Presentation: Equatable {
    case hidden
    case visible(PillContent)

    init(_ state: DaemonState) {
        switch state {
        case .recording: self = .visible(.waveform)
        case .transcribing: self = .visible(.shimmer)
        case .idle, .stopped: self = .hidden
        }
    }
}

/// Smoothed 0...1 levels indexed by frame number since the last clear, plus the
/// playout clock that turns bursty arrivals into a steady scroll position.
struct LevelHistory {
    private var levels = [Float](repeating: 0, count: historyCapacity)
    private var received = 0
    private var lastSeq: UInt32?
    private var smoothed: Float = 0
    private var clockOrigin: CFTimeInterval?

    mutating func clear() {
        self = LevelHistory()
    }

    /// Returns true when a sequence gap cleared the history first.
    @discardableResult
    mutating func push(_ frame: AudioFrame, at now: CFTimeInterval) -> Bool {
        let gap = lastSeq.map { frame.seq != $0 &+ 1 } ?? false
        if gap { clear() }
        lastSeq = frame.seq

        let target = Swift.max(0, Swift.min(1, (frame.peakDbfs - floorDbfs) / (fullScaleDbfs - floorDbfs)))
        smoothed += (target - smoothed) * (target > smoothed ? 0.6 : 0.15)
        levels[received % levels.count] = smoothed

        var origin = clockOrigin ?? now
        if (now - origin) * frameHz > Double(received) + playoutDelayFrames {
            // The display caught up and waited: resume from where it stopped.
            origin = now - (Double(Swift.max(received - 1, 0)) + playoutDelayFrames) / frameHz
        }
        clockOrigin = origin
        received += 1
        return gap
    }

    /// Fractional frame number drawn at the right edge of the waveform.
    func rightEdge(at now: CFTimeInterval) -> Double {
        guard let origin = clockOrigin else { return 0 }
        return Swift.min((now - origin) * frameHz - playoutDelayFrames, Double(received - 1))
    }

    func barLevel(_ bar: Int) -> Float {
        let first = bar * framesPerBar
        let last = first + framesPerBar - 1
        guard first >= Swift.max(0, received - levels.count), last < received else { return 0 }
        var peak: Float = 0
        for frame in first...last {
            peak = Swift.max(peak, levels[frame % levels.count])
        }
        return peak
    }
}

// MARK: - Plumbing

struct Options {
    var debug = false
    var runtimeDir = ((ProcessInfo.processInfo.environment["XDG_RUNTIME_DIR"] ?? NSTemporaryDirectory()) as NSString)
        .appendingPathComponent("voxtype")

    init(arguments: [String]) {
        var args = arguments.makeIterator()
        while let arg = args.next() {
            switch arg {
            case "--debug":
                debug = true
            case "--runtime-dir":
                guard let dir = args.next() else { Options.usage() }
                runtimeDir = dir
            default:
                Options.usage()
            }
        }
    }

    static func usage() -> Never {
        FileHandle.standardError.write(Data("usage: voxtype-overlay [--debug] [--runtime-dir DIR]\n".utf8))
        exit(2)
    }
}

struct Log: Sendable {
    let enabled: Bool
    let start = CACurrentMediaTime()

    func callAsFunction(_ message: @autoclosure () -> String) {
        guard enabled else { return }
        let line = String(format: "%8.3f  ", CACurrentMediaTime() - start) + message() + "\n"
        FileHandle.standardError.write(Data(line.utf8))
    }
}

/// Reads frames on its own thread. The daemon drops a subscriber that falls
/// 300 ms behind, so this thread never waits on the main thread.
final class AudioSocketReader: Sendable {
    let path: String
    let log: Log
    let onFrames: @Sendable ([AudioFrame]) -> Void

    init(path: String, log: Log, onFrames: @escaping @Sendable ([AudioFrame]) -> Void) {
        self.path = path
        self.log = log
        self.onFrames = onFrames
    }

    func start() {
        let thread = Thread { self.run() }
        thread.name = "voxtype-audio-socket"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func run() {
        var reportedFailure = false
        while true {
            let fd = socket(AF_UNIX, SOCK_STREAM, 0)
            if fd >= 0 && connectSocket(fd) {
                reportedFailure = false
                log("audio socket connected")
                readUntilClosed(fd)
                log("audio socket closed, reconnecting")
            } else if !reportedFailure {
                reportedFailure = true
                log("audio socket unavailable (\(String(cString: strerror(errno)))), retrying every 1 s")
            }
            if fd >= 0 { close(fd) }
            sleep(1)
        }
    }

    private func connectSocket(_ fd: Int32) -> Bool {
        var address = sockaddr_un()
        let pathBytes = Array(path.utf8)
        guard pathBytes.count < MemoryLayout.size(ofValue: address.sun_path) else {
            errno = ENAMETOOLONG
            return false
        }
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: pathBytes) }
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) == 0
            }
        }
    }

    private func readUntilClosed(_ fd: Int32) {
        var pending: [UInt8] = []
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = chunk.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if count < 0 && errno == EINTR { continue }
            if count <= 0 { return }
            pending.append(contentsOf: chunk[..<count])
            let whole = pending.count - pending.count % AudioFrame.byteCount
            guard whole > 0 else { continue }
            let frames = pending.withUnsafeBytes { raw in
                stride(from: 0, to: whole, by: AudioFrame.byteCount).map { AudioFrame(raw, at: $0) }
            }
            pending.removeFirst(whole)
            onFrames(frames)
        }
    }
}

// MARK: - Overlay

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class PillView: NSView {
    var history = LevelHistory()
    var content = PillContent.waveform

    private var barsRect: NSRect {
        NSRect(x: barsLeading, y: (bounds.height - barMaxHeight) / 2,
               width: bounds.width - barsLeading - barsTrailing, height: barMaxHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        let now = CACurrentMediaTime()
        let radius = bounds.height / 2 - 0.5
        let pill = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
        NSColor(white: 0.07, alpha: 0.88).setFill()
        pill.fill()
        NSColor(white: 1, alpha: 0.12).setStroke()
        pill.stroke()

        switch content {
        case .waveform:
            drawDot(NSColor(srgbRed: 1, green: 0.27, blue: 0.23, alpha: 1))
            let history = history
            drawBars(rightEdge: history.rightEdge(at: now)) { bar, _ in (history.barLevel(bar), 0.92) }
        case .shimmer:
            let pulse = CGFloat(0.5 + 0.5 * sin(now * 2 * .pi * 1.2))
            drawDot(NSColor(white: 1, alpha: 0.3 + 0.5 * pulse))
            let rect = barsRect
            let sweep = rect.minX - 30 + CGFloat((now * 0.8).truncatingRemainder(dividingBy: 1)) * (rect.width + 60)
            drawBars(rightEdge: 0) { _, x in
                let band = exp(-pow((x - sweep) / 18, 2))
                return (Float(0.05 + 0.25 * band), 0.3 + 0.62 * band)
            }
        }
    }

    private func drawDot(_ color: NSColor) {
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: 13, y: bounds.midY - 3.5, width: 7, height: 7)).fill()
    }

    /// Bars sit on a grid that scrolls with `rightEdge`, a frame number placed at
    /// the right end of the bar area. `style` gives each bar's level and alpha.
    private func drawBars(rightEdge: Double, style: (Int, CGFloat) -> (level: Float, alpha: CGFloat)) {
        let rect = barsRect
        let pointsPerFrame = barPitch / CGFloat(framesPerBar)
        let lastBar = Int((rightEdge / Double(framesPerBar)).rounded(.up)) + 1
        let firstBar = lastBar - Int(rect.width / barPitch) - 3
        for bar in firstBar...lastBar {
            let centerFrame = Double(bar * framesPerBar) + Double(framesPerBar - 1) / 2
            let x = rect.maxX - CGFloat(rightEdge - centerFrame) * pointsPerFrame
            let fade = min(1, max(0, min(x - rect.minX, rect.maxX - x) / edgeFadeWidth))
            guard fade > 0 else { continue }
            let (level, alpha) = style(bar, x)
            let height = barWidth + CGFloat(level) * (rect.height - barWidth)
            NSColor(white: 1, alpha: alpha * fade).setFill()
            NSBezierPath(roundedRect: NSRect(x: x - barWidth / 2, y: rect.midY - height / 2, width: barWidth, height: height),
                         xRadius: barWidth / 2, yRadius: barWidth / 2).fill()
        }
    }
}

struct DebugStats {
    var frames = 0
    var ticks = 0
    var firstSeq: UInt32?
    var lastSeq: UInt32 = 0
    var peakDbfs: Float = -120
}

@MainActor
final class OverlayController: NSObject {
    private let statePath: String
    private let log: Log
    private let pill = PillView(frame: NSRect(origin: .zero, size: pillSize))
    private let panel: OverlayPanel
    private var daemonState = DaemonState.stopped
    private var presentation = Presentation.hidden
    private var displayLink: CADisplayLink?
    private var fadeGeneration = 0
    private var stats = DebugStats()

    init(runtimeDir: String, log: Log) {
        statePath = (runtimeDir as NSString).appendingPathComponent("state")
        self.log = log
        panel = OverlayPanel(contentRect: pill.frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        super.init()
        panel.contentView = pill
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.isExcludedFromWindowsMenu = true
        panel.animationBehavior = .none
    }

    func start() {
        pollState()
        let poll = Timer(timeInterval: 0.1, target: self, selector: #selector(pollState), userInfo: nil, repeats: true)
        poll.tolerance = 0.02
        RunLoop.main.add(poll, forMode: .common)
        if log.enabled {
            RunLoop.main.add(Timer(timeInterval: 1, target: self, selector: #selector(reportStats), userInfo: nil, repeats: true),
                             forMode: .common)
        }
    }

    func ingest(_ frames: [AudioFrame]) {
        let now = CACurrentMediaTime()
        for frame in frames where pill.history.push(frame, at: now) {
            log("seq gap at \(frame.seq), history cleared")
        }
        guard let first = frames.first, let last = frames.last else { return }
        stats.frames += frames.count
        stats.firstSeq = stats.firstSeq ?? first.seq
        stats.lastSeq = last.seq
        stats.peakDbfs = frames.reduce(stats.peakDbfs) { max($0, $1.peakDbfs) }
    }

    @objc private func pollState() {
        let next = DaemonState.read(statePath)
        guard next != daemonState else { return }
        log("state \(daemonState) -> \(next)")
        daemonState = next
        present(Presentation(next))
    }

    private func present(_ next: Presentation) {
        guard next != presentation else { return }
        let wasHidden = presentation == .hidden
        presentation = next
        switch next {
        case .hidden:
            fadeOut()
        case .visible(let content):
            if content == .waveform { pill.history.clear() }
            pill.content = content
            if wasHidden { fadeIn() }
        }
    }

    private func fadeIn() {
        fadeGeneration += 1
        panel.setFrameOrigin(bottomCenterOnMouseScreen())
        if !panel.isVisible { panel.alphaValue = 0 }
        panel.orderFrontRegardless()
        if displayLink == nil {
            let link = pill.displayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        displayLink?.isPaused = false
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            panel.animator().alphaValue = 1
        }
        log("shown at \(NSStringFromRect(panel.frame)), primary screen height \(NSScreen.screens.first?.frame.height ?? 0), "
            + "app active \(NSApp.isActive), panel key \(panel.isKeyWindow)")
    }

    private func fadeOut() {
        fadeGeneration += 1
        let generation = fadeGeneration
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated {
                guard self.fadeGeneration == generation else { return }
                self.panel.orderOut(nil)
                self.displayLink?.isPaused = true
                self.log("hidden, display link paused")
            }
        })
    }

    private func bottomCenterOnMouseScreen() -> NSPoint {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else {
            return .zero
        }
        let area = screen.visibleFrame
        return NSPoint(x: (area.midX - pillSize.width / 2).rounded(), y: area.minY + pillBottomInset)
    }

    @objc private func tick(_ link: CADisplayLink) {
        pill.needsDisplay = true
        stats.ticks += 1
    }

    @objc private func reportStats() {
        defer { stats = DebugStats() }
        guard stats.frames > 0 || stats.ticks > 0 else { return }
        var line = "render \(stats.ticks)/s"
        if let first = stats.firstSeq {
            line = "audio \(stats.frames) frames/s, seq \(first)...\(stats.lastSeq), peak "
                + String(format: "%.1f", stats.peakDbfs) + " dBFS, " + line
        }
        log(line)
    }
}

// MARK: - Main

let options = Options(arguments: Array(CommandLine.arguments.dropFirst()))
let log = Log(enabled: options.debug)
log("runtime dir \(options.runtimeDir)")
NSApplication.shared.setActivationPolicy(.accessory)
let controller = MainActor.assumeIsolated { OverlayController(runtimeDir: options.runtimeDir, log: log) }
MainActor.assumeIsolated { controller.start() }
AudioSocketReader(path: (options.runtimeDir as NSString).appendingPathComponent("audio.sock"), log: log) { frames in
    DispatchQueue.main.async { controller.ingest(frames) }
}.start()
NSApplication.shared.run()
