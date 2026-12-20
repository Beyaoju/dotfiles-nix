{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # nix-homebrew stamps its version and ships a launcher for the Homebrew
  # release in its own flake.lock. The Homebrew code comes from brew-src in
  # flake.nix, which follows Git transport. Both must be the same release, or
  # brew fails at startup.
  brewSrcRef = (lib.importJSON ../flake.lock).nodes.brew-src.original.ref;
  nixHomebrewRef = "refs/tags/${config.nix-homebrew.package.version}";
  asUser = ''launchctl asuser "$(id -u -- ${username})" sudo --user=${username} --set-home --'';

  # Tinycast stores each shortcut as a JSON string, in Carbon's modifier masks
  # and virtual key codes
  shortcut =
    carbonModifiers: carbonKeyCode:
    builtins.toJSON {
      combo._0 = { inherit carbonModifiers carbonKeyCode; };
    };
  cmd = 256;
  ctrlShift = 4608;
  # Tinycast's Hyper key with Shift included: control, option, shift and command
  hyper = 6912;

  appShortcuts = {
    "com.apple.Notes" = shortcut hyper 45; # N
    "com.google.Chrome" = shortcut hyper 11; # B
    "com.microsoft.Outlook" = shortcut hyper 31; # O
    "com.microsoft.teams2" = shortcut hyper 4; # H
    "com.mitchellh.ghostty" = shortcut hyper 49; # space
    "com.postmanlabs.mac" = shortcut hyper 35; # P
    "com.spotify.client" = shortcut hyper 46; # M
    "com.tinyspeck.slackmacgap" = shortcut hyper 1; # S
  };

  # Voxtype's Homebrew cask is stale and installs the CLI, not the app, so the
  # app comes from the release DMG
  voxtypeVersion = "1.3.2";
  voxtypeDmg = pkgs.fetchurl {
    url = "https://github.com/peteonrails/voxtype/releases/download/v${voxtypeVersion}/voxtype-${voxtypeVersion}-macos-universal.dmg";
    hash = "sha256-+QqLngye8dp40av7/Pbz8QXdbykmG1dTBo5iTjhYLjU=";
  };
  voxtypeOverlay = pkgs.callPackage ../packages/voxtype-overlay { };

  # Installs the pinned Voxtype.app into the directory in $1, /Applications by
  # default, unless that version is already there
  installVoxtype = pkgs.writeShellScript "install-voxtype" ''
    set -euo pipefail

    target=$(cd -- "''${1:-/Applications}" && pwd -P)
    app="$target/Voxtype.app"
    installed=$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - \
      "$app/Contents/Info.plist" 2>/dev/null || true)
    if [[ "$installed" == "${voxtypeVersion}" ]]; then
      echo "Voxtype ${voxtypeVersion} is already at $app, skipping"
      exit 0
    fi
    echo "installing Voxtype ${voxtypeVersion} at $app, replacing ''${installed:-nothing}"

    stage=$(/usr/bin/mktemp -d /tmp/voxtype-install.XXXXXX)
    /usr/bin/hdiutil attach -quiet -nobrowse -noautoopen -readonly -mountpoint "$stage/dmg" ${voxtypeDmg}
    trap '/usr/bin/hdiutil detach -quiet "$stage/dmg"' EXIT
    /usr/bin/ditto "$stage/dmg/Voxtype.app" "$stage/Voxtype.app"
    /usr/bin/hdiutil detach -quiet "$stage/dmg"
    trap - EXIT
    # The release is only linker-signed, which Gatekeeper rejects. An ad hoc
    # signature binds Info.plist and names the bundle io.voxtype.daemon.
    /usr/bin/codesign --force --sign - "$stage/Voxtype.app"

    # Quitting Voxtype leaves its daemon running, so stop every process that
    # runs from inside this bundle, and nothing else
    pids=()
    voxtype=false
    menubar=false
    while read -r pid cmd; do
      if [[ "$cmd" == "$app/Contents/"* ]]; then
        pids+=("$pid")
      fi
      case "$cmd" in
        "$app/Contents/MacOS/voxtype-bin"*) voxtype=true ;;
        "$app/Contents/MacOS/VoxtypeMenubar.app/"*) menubar=true ;;
      esac
    done < <(/bin/ps -x -U "$(/usr/bin/id -u)" -ww -o pid= -o command=)
    if (( ''${#pids[@]} > 0 )); then
      echo "stopping processes ''${pids[*]}"
      kill -TERM "''${pids[@]}" 2>/dev/null || true
      for _ in {1..50}; do
        alive=false
        for pid in "''${pids[@]}"; do
          if kill -0 "$pid" 2>/dev/null; then
            alive=true
          fi
        done
        "$alive" || break
        /bin/sleep 0.1
      done
    fi

    if [[ -e "$app" ]]; then
      /bin/mv "$app" "$stage/previous-Voxtype.app"
      echo "moved the previous app to $stage/previous-Voxtype.app"
    fi
    /bin/mv "$stage/Voxtype.app" "$app"

    # Reopen what was running, by path, because other copies with the same
    # bundle ID can be registered
    if "$voxtype"; then
      /usr/bin/open -g "$app"
    fi
    if "$menubar"; then
      /usr/bin/open -g "$app/Contents/MacOS/VoxtypeMenubar.app"
    fi
  '';
in
{
  assertions = [
    {
      assertion = brewSrcRef == nixHomebrewRef;
      message = "brew-src in flake.nix is ${brewSrcRef}, but nix-homebrew expects ${nixHomebrewRef}. Set brew-src to ${nixHomebrewRef} and run `nix flake update brew-src`.";
    }
  ];

  nix.enable = false;
  nixpkgs.hostPlatform = "aarch64-darwin";
  security.pam.services.sudo_local.enable = false;

  nix-homebrew = {
    enable = true;
    user = username;
    autoMigrate = true;
  };

  system = {
    primaryUser = username;
    stateVersion = 6;

    defaults.universalaccess = {
      reduceMotion = true;
      reduceTransparency = true;
    };
    defaults.dock = {
      launchanim = false;
      mineffect = "scale";
    };
    # Voxtype's hotkey is Fn, which macOS also binds to Emoji & Symbols
    defaults.hitoolbox.AppleFnUsageType = "Do Nothing";

    defaults.CustomUserPreferences."com.tinycast.app" = {
      "hotkey.togglePalette" = shortcut cmd 49; # space

      windowManagementEnabled = true;
      "hotkey.windowCommand.left-half" = shortcut ctrlShift 123; # left
      "hotkey.windowCommand.right-half" = shortcut ctrlShift 124; # right
      "hotkey.windowCommand.top-half" = shortcut ctrlShift 126; # up
      "hotkey.windowCommand.bottom-half" = shortcut ctrlShift 125; # down
      "hotkey.windowCommand.top-left-quarter" = shortcut ctrlShift 32; # U
      "hotkey.windowCommand.top-right-quarter" = shortcut ctrlShift 34; # I
      "hotkey.windowCommand.bottom-left-quarter" = shortcut ctrlShift 38; # J
      "hotkey.windowCommand.bottom-right-quarter" = shortcut ctrlShift 40; # K
      "hotkey.windowCommand.maximize" = shortcut ctrlShift 3; # F

      hyperKeyPhysicalKey = "capsLock";
      hyperKeyQuickPress = "escape";

      # Tinycast only loads shortcuts for the apps listed here
      boundAppBundleIDs = lib.attrNames appShortcuts;
    }
    // lib.mapAttrs' (id: lib.nameValuePair "hotkey.app.${id}") appShortcuts;

    # Frees Cmd+Space for Tinycast. Setting AppleSymbolicHotKeys through
    # system.defaults would replace every system shortcut, so only Spotlight's
    # entry (64) is rewritten, then applied without logging out.
    activationScripts.postActivation.text = ''
      ${asUser} defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 64 \
        '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>1048576</integer></array><key>type</key><string>standard</string></dict></dict>'
      ${asUser} /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u

      # TextInputSwitcher handles the Fn key and reads AppleFnUsageType only
      # when it starts. It ignores SIGTERM, and launchd starts it again on the
      # next Fn press. pkill exits 1 when it is not running.
      /usr/bin/pkill -KILL -x -u ${username} TextInputSwitcher || [ $? -eq 1 ]

      # As the user, who owns /Applications/Voxtype.app
      ${asUser} ${installVoxtype}

      # Without --target, setup skill fails when no coding agent is installed.
      ${asUser} /Applications/Voxtype.app/Contents/MacOS/voxtype-bin setup skill --target all
    '';
  };

  # nix-darwin's agents rather than Home Manager's, to keep every Voxtype piece
  # in this file. Labels are org.nixos.<name>.
  launchd.user.agents = {
    # Starts Voxtype through LaunchServices so it keeps its permission grants.
    # A voxtype-bin started by launchd itself gets no microphone. It opens the
    # app by path because other copies with the same bundle ID can be
    # registered. open exits at once, so there is no KeepAlive.
    voxtype.serviceConfig = {
      ProgramArguments = [
        "/usr/bin/open"
        "-g"
        "/Applications/Voxtype.app"
      ];
      RunAtLoad = true;
    };
    # command waits for the /nix/store volume to mount before it starts the
    # overlay
    voxtype-overlay = {
      command = "${voxtypeOverlay}/bin/voxtype-overlay";
      serviceConfig = {
        RunAtLoad = true;
        KeepAlive = true;
        ProcessType = "Interactive";
        LimitLoadToSessionType = "Aqua";
      };
    };
  };

  homebrew = {
    enable = true;
    brews = [ "herdr" ];
    casks = [
      "ghostty"
      "tinycast"
    ];
    onActivation = {
      autoUpdate = false;
      cleanup = "none";
      upgrade = false;
    };
  };

  users.users.${username}.home = "/Users/${username}";
  fonts.packages = [
    pkgs.nerd-fonts.hack
    pkgs.nerd-fonts.jetbrains-mono
  ];
}
