# dotfiles

A declarative development environment for an Apple Silicon Mac and an x86_64
Omarchy machine, managed with Nix and a small CLI called `dot`.

## Overview

This repository holds the packages, programs, and configuration files for both
machines. macOS uses nix-darwin with Home Manager embedded as a module. Omarchy
uses standalone Home Manager on top of Arch Linux. Both hosts import the same
Home Manager module for packages and dotfiles, and `flake.lock` pins every
upstream input for reproducible rebuilds. The `dot` command applies, updates,
checks, and diagnoses the configuration on either host.

### Key features

- **One-command setup.** `./bin/dot apply` builds and activates either host
  from a fresh clone.
- **One module for two operating systems.** macOS and Omarchy share
  `modules/home.nix`, so the same authored configuration works on both.
- **Reproducible rebuilds.** `flake.lock` pins every input, and GitHub inputs
  use Git transport so managed networks can fetch them.
- **Live configuration.** Home Manager links config files out of the Nix store
  into this repository, so a config-only edit takes effect without a rebuild.
- **Health checks.** `dot doctor` compares the live environment with the
  repository and reports broken links, failing configs, shadowed commands,
  and Voxtype problems.
- **Agent support.** `AGENTS.md` tells coding agents how to work here, and
  skills in `agents/skills/` are linked into Claude Code and the shared
  `~/.agents/skills` directory.

## Quick start

Install Determinate Nix first, as [Prerequisites](#prerequisites) describes.

```sh
# Clone the repository anywhere
git clone https://github.com/Beyaoju/dotfiles-nix.git ~/src/dotfiles
cd ~/src/dotfiles

# Build and activate this host
./bin/dot apply
```

The first apply puts `dot` on `PATH`. Open a new shell to pick it up. Running
`dot` without arguments prints help.

## Repository structure

```text
~/.dotfiles/
├── agents/skills/        # Agent skills, linked into ~/.agents and ~/.claude
│   └── <name>/SKILL.md
├── bin/
│   ├── dot               # Main CLI tool
│   ├── apply-macos       # dot apply on macOS
│   ├── apply-omarchy     # dot apply on Omarchy
│   └── lib/common.sh     # Helpers shared by the scripts
├── config/               # Authored configuration, linked into ~/.config
│   ├── ghostty/
│   │   ├── config
│   │   ├── macos.conf
│   │   └── omarchy.conf
│   ├── herdr/config.toml
│   ├── nvim/
│   ├── rex/init.lua
│   ├── starship.toml
│   └── voxtype/config.toml
├── hosts/
│   ├── macos.nix         # nix-darwin, Homebrew, macOS defaults, and Voxtype
│   └── omarchy.nix       # Generic Linux settings for Home Manager
├── modules/home.nix      # Shared packages, programs, and links
├── packages/
│   └── voxtype-overlay/  # Voxtype's waveform overlay, one Swift file
├── flake.nix             # Inputs, host users, outputs, checks, and formatter
├── flake.lock            # Pinned inputs
├── .github/              # GitHub Actions workflows and the Dependabot config
├── AGENTS.md             # Instructions for AI agents
├── CLAUDE.md             # Imports AGENTS.md for Claude Code
└── README.md             # This file
```

## The `dot` CLI tool

`bin/dot` is the one entry point for applying, updating, and checking this
configuration on either host. Home Manager installs a small `dot` wrapper that
runs `~/.dotfiles/bin/dot`, so the command acts on the checkout that
`~/.dotfiles` points to. The wrapper runs the repository copy rather than a copy
in the Nix store, so an edit to `bin/dot` takes effect without an apply, the
same as the config files. Before the first activation, run it from the clone
as `./bin/dot`.

| Command | What it does |
| --- | --- |
| `dot apply` | Builds and activates this host's configuration through `bin/apply-macos` or `bin/apply-omarchy`. |
| `dot update` | Runs `git pull --ff-only`, then `dot apply`. |
| `dot doctor` | Compares the live environment with the repository. It exits 1 if any check fails. |
| `dot check` | Runs `nix fmt -- --check` on every tracked `.nix` file, the scripts in `checks/`, actionlint on the workflows, then `nix flake check --all-systems --no-build`. It changes nothing. |
| `dot edit` | Opens the repository in `$EDITOR`, or in `nvim` when `$EDITOR` is unset. |
| `dot help` | Prints usage. `dot` with no arguments does the same. |

### Installation commands

#### `dot apply`

```sh
# First activation, before dot is on PATH
./bin/dot apply

# Every activation after that
dot apply
```

Builds and activates this host's configuration. `dot apply` hands off to
`bin/apply-macos` or `bin/apply-omarchy`. Those scripts verify the current
platform. On macOS, apply builds `lib.mkDarwin` for the current user.
On Omarchy, apply checks the current username before changing anything.

**What it does on macOS:**

1. Confirms the platform is macOS and that Nix is available.
2. Creates `~/.dotfiles` as a link to the checkout when it does not exist.
3. Builds `lib.mkDarwin "<current user>"`, so any account can apply without
   being named in `flake.nix`.
4. Requests administrator access only to update the system profile and
   activate the already built closure. Activation installs Homebrew packages,
   applies macOS defaults, and links the Home Manager files.

Keeping network fetches outside the administrator phase also preserves
system-managed certificate trust.

**What it does on Omarchy:**

1. Confirms the platform is Linux and that Nix is available.
2. Reads the current user with `id -un` and refuses root. The configuration
   is built for that account, so no account name is required in `flake.nix`.
3. Creates the stable `~/.dotfiles` alias.
4. Builds the pinned Home Manager generation, preserves colliding files with
   the suffix `hm-backup`, and activates it.

The first Omarchy build can take time because Herdr is built from its pinned
source. The shared module also installs the `home-manager` and `dot` commands
into the user profile.

Home Manager uses the backup suffix `hm-backup` during activation. If an
unmanaged destination already exists, it is preserved instead of silently
overwritten. The agent skill links replace an existing symbolic link instead,
as [Agent skills](#agent-skills) explains.

### Maintenance commands

#### `dot update`

```sh
dot update
```

- Pulls the latest changes with `git pull --ff-only`
- Runs `dot apply` with the newly pulled `bin/dot`

`dot update` pulls with `--ff-only` so it never creates a merge commit. If the
local branch has diverged from its upstream, the pull stops and nothing is
applied until you resolve it.

#### `dot doctor`

```sh
dot doctor
```

Compares the live environment with the repository. Each result line starts
with `ok`, `warn`, or `fail`, and the command exits 1 if any check fails.
`dot doctor` runs six checks:

1. `~/.dotfiles` resolves to this repository.
2. Every link that the active Home Manager generation manages is in place and
   resolves.
3. The tool checks in [Testing changes](#testing-changes) pass.
4. No command that Home Manager installs is shadowed by an earlier `PATH`
   entry, such as a Homebrew `starship`. This check warns instead of failing.
5. Each skill in `agents/skills/` has a `SKILL.md`, is tracked by git, and is
   linked by the active generation. A missing `SKILL.md` fails. An untracked
   or unlinked skill warns.
6. On macOS, Voxtype is installed and running, and `voxtype doctor` finds no
   problem. Each problem it finds, such as a speech model that is not
   downloaded, is passed on with Voxtype's own fix. Its errors fail and its
   warnings warn.

#### `dot check`

```sh
dot check
```

`dot check` runs `nix fmt -- --check` on every tracked `.nix` file, then every
script in `checks/*.py`, then actionlint, then
`nix flake check --all-systems --no-build`.

- The scripts check files Nix does not evaluate: `flake.lock`, the Neovim and
  Ghostty configs, and the workflows. The flake check evaluates without
  building, so they run as scripts here. Building checks runs them again as
  `checks.x86_64-linux.<name>`.
- `checks/config.nix` checks the evaluated hosts. Homebrew activation leaves
  unrelated formulae alone, macOS installs no `git` command, Herdr and Rex
  config directories are not linked whole, and no tool-managed skill is
  linked. Evaluation is enough to run it, so the flake check reports it as
  `checks.x86_64-linux.config`.
- actionlint checks the workflow files, including ShellCheck on each `run:`
  script. It and ShellCheck come from the `nixpkgs` that `flake.lock` pins.

Each error names the fix. It only reports. To rewrite the files the formatter
flags, run the formatter directly:

```sh
nix fmt -- $(git ls-files '*.nix')
```

### Utility commands

#### `dot edit`

```sh
dot edit
```

Opens the repository in `$EDITOR`, or in `nvim` when `$EDITOR` is unset.

#### `dot help`

```sh
dot help
```

Prints usage. `dot` with no arguments, `-h`, and `--help` do the same.

## Configuration

### Package management

Packages are declared in Nix rather than installed by a command. Add a package
to the file below that matches its source, then run `dot check` and
`dot apply`.

#### Package files

**`modules/home.nix`** holds the packages both hosts share. Home Manager
installs:

- Neovim
- Starship, with zsh on macOS for autosuggestions and syntax highlighting
- ripgrep, fd, fzf, jq, and lazygit
- Node.js and Prettier
- Download tools required by `lazy.nvim` and Mason
- Git, Herdr `v0.9.5`, Hack Nerd Font, and `wl-clipboard` on Linux
- The Rex CLI on `PATH` on macOS
- A `voxtype` command on macOS that runs Voxtype's `voxtype-bin`
- A `dot` command that runs `~/.dotfiles/bin/dot`

**`hosts/macos.nix`** holds what only the Mac installs. nix-homebrew installs
or adopts Homebrew, and nix-darwin declares the brews and casks that should
stay consistent across machines. Homebrew is a deliberate package-management
layer here, not a workaround for any single package. Put a formula or cask in
`homebrew.brews` or `homebrew.casks` in `hosts/macos.nix` when Homebrew is the
natural source for it.

Herdr is one such entry, installed from its official Homebrew Core bottle
because that avoids source-only Rust dependencies some managed networks block.
The Homebrew activation is idempotent and does not automatically update or
remove unrelated formulae. Apple's system Git remains in use on macOS so it can
honor system-managed certificate authorities.

`hosts/macos.nix` also installs Voxtype from its release DMG rather than from
Homebrew, as [Voxtype](#voxtype) explains.

#### Pinned inputs

`flake.lock` pins every input that `flake.nix` declares, including nixpkgs,
Home Manager, nix-darwin, nix-homebrew, and Herdr. GitHub inputs use Git
transport because some managed networks block archive downloads while allowing
normal repository fetches.

Update all inputs explicitly, inspect the lockfile, build, and activate:

```sh
cd ~/.dotfiles
nix flake update
git diff -- flake.lock
dot check
```

Then run `dot apply` on each host the update affects.

### Agent skills

Skills authored in this repository live in `agents/skills/<name>/`, one
directory per skill, each with a `SKILL.md`. `modules/home.nix` reads that
directory with `builtins.readDir` and links every skill it finds into two
places:

- `~/.agents/skills/<name>`, the shared location that Codex, OpenCode, and
  other agents read
- `~/.claude/skills/<name>`, which Claude Code reads

Both are out-of-store links, so an edit to a `SKILL.md` takes effect at once.
Adding or removing a skill changes the set of links, and that takes a
`dot apply`.

The skill links set `force = true`. Home Manager moves an unmanaged file or
directory aside with the `hm-backup` suffix, but it stops activation rather
than replace a symbolic link it did not create. Both directories already held
hand-made links to these skills, so without `force` the first activation would
fail on them.

Skills that a tool installs and updates itself stay local and untracked.
Examples are the `plannotator` skills, `visual-explainer`, `rex` from
`rex skill setup`, the `twg` skills, and `voxtype-setup`, which macOS
activation writes with `voxtype setup skill`. Their tools rewrite them on
update, so a tracked copy would drift from the tool's version. They sit beside
the managed links in the same two directories, and Home Manager leaves them
alone.

A flake sees only files that git knows about. Nix evaluates this flake from the
tracked files, so `builtins.readDir` never sees an untracked skill directory,
and `dot apply` will not link it. Stage the directory with `git add` before you
apply. It does not need to be committed. `dot doctor` warns about a skill that
git does not track.

`AGENTS.md` is separate from the skills. It tells an agent how to work on this
repository, and `CLAUDE.md` imports it for Claude Code with a single
`@AGENTS.md` line.

### Key configurations

- **Neovim** comes from Nix with its supporting command-line tools. The
  configuration intentionally keeps `lazy.nvim` and Mason, so the first launch
  downloads pinned plugins and configured language servers into Neovim's user
  data directory. `config/nvim/lazy-lock.json` pins plugin revisions.
- **Herdr** keeps its logs, sockets, sessions, plugins, and workspace state
  local and writable under `~/.config/herdr`. Only its authored `config.toml`
  is managed.
- **Rex** is configured but never installed by this module. It has no Homebrew
  cask, so Rex.app is downloaded from superlogical once and then updates
  itself. Its `rex` CLI ships inside the app's server bundle, and
  `rex server install` does not yet cover macOS, so Home Manager adds that
  bundle's `Versions/Current/.../MacOS` directory to `PATH`, the same directory
  Rex exports to its own terminals as `REX_BIN_DIR`. Rex writes `ssh_config`
  and `terminfo-hosts` beside its config, so only the authored `init.lua` is
  managed.
- **Zsh** keeps the conventional `~/.zshrc`, `~/.zprofile`, and `~/.zshenv`
  rather than the `~/.config/zsh` location `xdg.enable` would otherwise select.
- **Starship** reads `config/starship.toml` on both hosts.

#### Ghostty

Ghostty is configured but never installed by this module. macOS gets it from
the `ghostty` cask in `hosts/macos.nix`. Omarchy keeps the copy its own
packages provide, so the two hosts can run different Ghostty versions.

That is also why the configuration is split. Ghostty rejects an unknown key
as a hard error rather than warning about it, so a key one platform's build
does not recognise would stop the terminal from starting. `config/ghostty/config`
holds only keys both builds share and ends with `config-file = ?platform.conf`,
which resolves relative to the file's own directory. `modules/home.nix` links
exactly one platform file there. `dot doctor` runs Ghostty's own validator on
the linked files, and CI runs it on both hosts, with the cask's Ghostty on
macOS and nixpkgs' Ghostty for Omarchy.

The platform files also settle who owns the colours. macOS pins Catppuccin
Mocha directly. Omarchy includes the generated theme's `ghostty.conf`, so
Ghostty follows `omarchy-theme-set` instead of pinning a palette that drifts
from the desktop after a theme switch. Omarchy 4 keeps that file at
`~/.local/state/omarchy/current/theme/ghostty.conf`. Omarchy 3.8 and earlier
kept it at `~/.config/omarchy/current/theme/ghostty.conf`. Both includes are
optional, and the newer path is listed second so it wins when both exist. A
missing theme file leaves Ghostty on its built-in colours instead of breaking
startup.

Omarchy 4's default terminal is foot. This checkout does not replace
`~/.config/foot/foot.ini`, so foot keeps the theme include Omarchy ships.
The Ghostty files here are for the Ghostty window this configuration manages.

#### Voxtype

Voxtype is the dictation app on macOS. `hosts/macos.nix` installs it, starts
it at login, and runs a small waveform overlay beside it.
`config/voxtype/config.toml` holds its settings and is linked on macOS only,
because Omarchy manages its own Voxtype. Voxtype's Settings app saves by
replacing that link with a plain file, and `dot doctor` then reports the link
as replaced. Change settings in `config/voxtype/config.toml` or with
`voxtype config set`, which writes through the link. The app's binary is
`/Applications/Voxtype.app/Contents/MacOS/voxtype-bin`. Home Manager installs a
`voxtype` command that runs it, so Voxtype's docs and the fixes that
`voxtype doctor` prints work as written.

Voxtype's hotkey is Fn. macOS binds Fn to Emoji & Symbols by default, so
`hosts/macos.nix` sets **Press 🌐 key to** to **Do Nothing** through
`system.defaults.hitoolbox.AppleFnUsageType`. `TextInputSwitcher`, the macOS
process that handles Fn, reads that setting only when it starts, so activation
stops it. launchd starts it again on the next Fn press, and the setting applies
without logging out.

`dot doctor` reports when Voxtype is missing or not running, and passes on
every problem `voxtype doctor` finds.

`config/voxtype/config.toml` turns Voxtype's own OSD off, because the macOS app
ships no OSD frontend and the overlay replaces it. The daemon serves the audio
socket that the overlay reads either way. Each activation also runs
`voxtype setup skill --target all`. It writes the `voxtype-setup` skill for
coding agents to `~/.claude/skills` and `~/.agents/skills`, matched to the
installed Voxtype version, and leaves a copy you edited alone.

The app comes from the GitHub release DMG, pinned by version and hash. The
`peteonrails/voxtype` Homebrew tap has a cask, but it is stale. It pins 0.7.5
and installs the command-line binary, not the app. On each activation a script
compares `/Applications/Voxtype.app` with the pinned version and does nothing
when they match. Otherwise it copies the app out of the DMG with `ditto` and
signs it ad hoc with `codesign --force --sign -`, as your user. The release is
only linker-signed, and Gatekeeper rejects it as shipped. The ad hoc signature
binds `Info.plist` and gives the bundle the identifier `io.voxtype.daemon`.

Before it replaces an older app, the script stops every process that runs
from inside the bundle. Quitting Voxtype is not enough, because its daemon
keeps running. The old app moves to a directory under `/tmp`. Voxtype and its
menu bar app then reopen from the new bundle if they were running before.

macOS ties Voxtype's Accessibility, Input Monitoring, and Microphone grants to
the app's CDHash, the hash of its code signature. A new version has a new
CDHash, so grant the three permissions again after `dot apply` installs it.
This configuration cannot grant them. Only a configuration profile from an
MDM server can pre-approve privacy permissions, and even such a profile
cannot allow Microphone or Input Monitoring.

The speech model is not part of this configuration. On a new Mac, activation
installs Voxtype but does not open it, because the login agent runs before
the install. Download the model, then open Voxtype once to grant its
permissions:

```sh
voxtype setup --download --model base.en
open /Applications/Voxtype.app
```

Two launch agents run at login. `org.nixos.voxtype` runs
`open -g /Applications/Voxtype.app`, so LaunchServices starts the app with its
permission grants. A `voxtype-bin` that launchd starts directly gets no
microphone. Leave **Start at Login** off in Voxtype's menu bar for the same
reason, because it writes a launchd agent of its own.
`org.nixos.voxtype-overlay` keeps the overlay running.

The overlay in `packages/voxtype-overlay/` is one Swift file. nixpkgs' Swift
is not in the binary cache for Darwin, so building with it would compile the
whole toolchain. The package uses the Xcode Command Line Tools' `swiftc`
instead. That build is impure. It works because Nix on this Mac runs with
`sandbox = false`, and it needs the Command Line Tools, which Apple's Git
already requires.

### Architecture highlights

```text
flake.nix
├── darwinConfigurations.austinb
│   ├── hosts/macos.nix
│   ├── nix-homebrew
│   └── modules/home.nix
├── darwinConfigurations.beyaoju
│   ├── hosts/macos.nix
│   ├── nix-homebrew
│   └── modules/home.nix
└── homeConfigurations.omarchy
    ├── hosts/omarchy.nix
    └── modules/home.nix

modules/home.nix
├── shared packages, including the dot command
├── Neovim
├── Herdr
├── shared config files
└── agent skills
```

| Output | Platform | Activation |
| --- | --- | --- |
| `austinb`, `beyaoju` | `aarch64-darwin` | Evaluated by CI. The `macOS` workflow builds them on demand. `dot apply` builds `lib.mkDarwin "<current user>"`, which is the same derivation for these two |
| `omarchy` | `x86_64-linux` | Built by CI. `dot apply` builds `lib.mkOmarchyHome "<current user>"` |

- **Accounts** are not hardcoded. `bin/apply-macos` and `bin/apply-omarchy`
  pass `id -un` to `lib.mkDarwin` and `lib.mkOmarchyHome`, and the home
  directory follows as `/Users/<name>` or `/home/<name>`. `users` in
  `flake.nix` only names the accounts that CI checks as named outputs.
- **Out-of-store links** point each managed path into the repository, so
  editing either path edits the repository directly. Config-only changes take
  effect without a Home Manager switch. Package and system changes still
  create a new immutable generation when activated.
- **`~/.dotfiles`** is a stable alias for the repository. `./bin/dot apply`
  creates it as a symbolic link to the current checkout when it does not
  exist, so the actual clone can live anywhere. If that path already points
  somewhere else, activation stops with an error rather than replacing it.

Home Manager links:

- `~/.dotfiles/config/nvim/` to `~/.config/nvim`
- `~/.dotfiles/config/herdr/config.toml` to `~/.config/herdr/config.toml`
- `~/.dotfiles/config/rex/init.lua` to `~/.config/rex/init.lua`
- `~/.dotfiles/config/starship.toml` to `~/.config/starship.toml`
- On macOS only, `~/.dotfiles/config/voxtype/config.toml` to
  `~/.config/voxtype/config.toml`
- `~/.dotfiles/config/ghostty/config` to `~/.config/ghostty/config`
- One of `~/.dotfiles/config/ghostty/{macos,omarchy}.conf` to
  `~/.config/ghostty/platform.conf`
- Each `~/.dotfiles/agents/skills/<name>/` to both `~/.agents/skills/<name>`
  and `~/.claude/skills/<name>`

## Environment setup

### Prerequisites

- An Apple Silicon Mac or an x86_64 Omarchy machine
- Git, from the Xcode Command Line Tools on macOS or from pacman on Omarchy
- Determinate Nix

This configuration expects Determinate Nix on both hosts. Determinate owns the
Nix daemon, nix-homebrew owns the Homebrew installation, and nix-darwin owns the
macOS system generation. That boundary is why `hosts/macos.nix` sets
`nix.enable = false`.

Review the installer and its system-level changes before running it. On macOS,
download and open the official signed
[Determinate Nix package](https://install.determinate.systems/determinate-pkg/stable/Universal),
then complete Apple's Installer prompts.

On Omarchy, use the official shell installer:

```sh
curl --proto '=https' --tlsv1.2 -sSf -L \
  https://install.determinate.systems/nix \
  | sh -s -- install
```

Open a new shell after installation and confirm flakes work:

```sh
nix --version
nix flake --help >/dev/null
```

### First-time setup

#### macOS

1. **Clone the repository anywhere.** Apple's Git comes with the Xcode Command
   Line Tools. If `git` is unavailable, run `xcode-select --install` and
   complete Apple's installer first.

   ```sh
   git clone https://github.com/Beyaoju/dotfiles-nix.git ~/src/dotfiles
   cd ~/src/dotfiles
   ```

   The location is not significant. The first apply creates `~/.dotfiles` as a
   stable alias for this checkout.

2. **Optionally evaluate and build without activating.** Nothing under `/etc`
   or `~/.config` changes during these checks.

   ```sh
   nix flake check --all-systems --no-build
   nix build --no-link ".#darwinConfigurations.$(id -un).system"
   ```

3. **Apply the configuration.** `dot` is not on `PATH` yet, so run it from the
   clone:

   ```sh
   ./bin/dot apply
   ```

4. **Verify the installation.** Activation installs the `dot` command. Open a
   new shell to pick it up, then run:

   ```sh
   dot doctor
   ```

#### Omarchy

1. **Clone the repository anywhere.** Install Git with pacman first if Omarchy
   does not already provide it:

   ```sh
   sudo pacman -S --needed git
   git clone https://github.com/Beyaoju/dotfiles-nix.git ~/src/dotfiles
   cd ~/src/dotfiles
   ```

   `dot apply` configures whichever account runs it. Run it as yourself, not
   under sudo.

2. **Optionally evaluate without activating.**

   ```sh
   nix flake check --all-systems --no-build
   ```

3. **Apply the standalone Home Manager configuration.** Run the same command
   used on macOS:

   ```sh
   ./bin/dot apply
   ```

4. **Verify the installation.** Open a new shell, then run `dot doctor`.

### Customization

#### Adding packages

Add a package for both hosts to `home.packages` in `modules/home.nix`, or to
its `lib.optionals pkgs.stdenv.isLinux` list when only Omarchy needs it. Add a
Homebrew formula or cask to `homebrew.brews` or `homebrew.casks` in
`hosts/macos.nix`. Then check and apply:

```sh
dot check
dot apply
```

#### Modifying configurations

Edit the files under `config/` in the repository, not the live paths under
`~/.config`. The live paths are links into the repository, so a config-only
change takes effect at once and needs no apply:

```sh
cd ~/.dotfiles
nvim config/nvim
nvim config/herdr/config.toml
git diff
```

To manage a new file, add a `home.file` entry that uses `mkOutOfStoreSymlink`
in `modules/home.nix`, then run `dot apply`.

#### Adding agent skills

Write the skill, stage it, apply, and confirm both links:

```sh
mkdir -p ~/.dotfiles/agents/skills/<name>
nvim ~/.dotfiles/agents/skills/<name>/SKILL.md
git -C ~/.dotfiles add agents/skills/<name>
dot apply
dot doctor
```

To remove a skill, run `git -C ~/.dotfiles rm -r agents/skills/<name>`, then
`dot apply`. Home Manager removes both links.

#### Machine-local settings

On macOS, zsh sources `~/.zshenv.local` and `~/.zshrc.local` when they exist.
Keep work certificates, secrets, and machine-specific tool paths in those
untracked files rather than in this repository.

#### Updating Neovim plugins

The active configuration points directly into the repository. Start Neovim and
update plugins normally:

```sh
cd ~/.dotfiles
nvim
```

Run `:Lazy update`, close Neovim, review `config/nvim/lazy-lock.json`, and
commit the intentional revision changes. No Home Manager activation is needed
for the updated lockfile.

## Troubleshooting

### Common issues

**`dot` is not found**

The first activation puts `dot` on `PATH`, and a shell opened before it may
not find the command. Open a new shell, or run the script from the clone:

```sh
./bin/dot apply
```

**Activation reports a file collision**

Inspect the destination and any adjacent `hm-backup` file before proceeding.
Do not delete Herdr runtime files when resolving a collision. Its managed
boundary is only `config.toml`.

**`./bin/dot apply` reports that `~/.dotfiles` points somewhere else**

Inspect it before changing anything:

```sh
ls -ld ~/.dotfiles
readlink ~/.dotfiles
```

The script intentionally does not replace an existing file, directory, or
unrelated symbolic link at that path.

**A command resolves to the wrong copy**

`dot doctor` warns when an earlier `PATH` entry shadows a command that Home
Manager installs. On macOS, `nvim` should resolve to
`/etc/profiles/per-user/<username>/bin/nvim`, while `herdr` should resolve to
`/opt/homebrew/bin/herdr`. On Omarchy, both should resolve through the Nix user
profile. Remove a duplicate Homebrew Neovim only after the Nix-managed version
passes the checks in [Testing changes](#testing-changes).

### Getting help

- Run `dot help` for the command overview.
- Run `dot doctor` to diagnose the live environment.
- Run `nix flake show` to list the available flake outputs.
- Read `checks/` for the conventions `dot check` enforces, and `AGENTS.md` for
  the rest an agent follows.

## Development

### Making changes

Edit the repository and review the change with `git diff`. Then check and
apply on either machine:

```sh
dot check
dot apply
```

For package or module changes, commit only after the relevant host activates
successfully and `dot doctor` passes. Config-only changes do not require
activation:

```sh
git add .
git commit -m "Update home configuration"
git push
```

### Testing changes

Before activation, `dot check` evaluates both hosts. After activation, run
`dot doctor`. It confirms that the managed links match the active generation,
that each tool accepts its configuration, that no earlier `PATH` entry
shadows a Home Manager command, and on macOS that Voxtype is ready:

```sh
dot doctor
```

The commands below are the manual form of those checks. A failing check prints
the tool's output under its `fail` line. Neovim exits 0 even when its
configuration throws, so read what `nvim --headless '+qa'` prints rather than
its exit status. `dot doctor` instead fails the check when startup leaves an
error in `v:errmsg`, after lazy.nvim has set up the plugins:

```sh
command -v nvim
command -v herdr
nvim --headless '+qa'
herdr config check
```

Ghostty treats an unknown key or theme as a hard error and does not start.
`dot doctor` runs Ghostty's own validator on the linked config. On macOS that
is the cask's binary, which is not on `PATH`. On Omarchy it is whichever
`ghostty` is on `PATH`, and the check warns when there is none:

```sh
/Applications/Ghostty.app/Contents/MacOS/ghostty +validate-config  # macOS
ghostty +validate-config                                           # Omarchy
```

On macOS, once Rex.app is installed, `rex` should resolve inside its server
bundle and read its config through the managed link. `dot doctor` runs
`rex config check` there, or warns when `rex` is not on `PATH`:

```sh
command -v rex
rex config check
```

### Continuous integration

GitHub Actions runs the workflows in `.github/workflows/`. Each `uses:` line
pins an action to a commit SHA, with the release tag in a comment. Every
workflow declares `permissions:` and every job sets `timeout-minutes`;
`checks/workflows.py` fails `dot check` when one does not.
Dependabot (`.github/dependabot.yml`) checks those actions every week and
opens a pull request when one has a new release.

**CI** (`.github/workflows/ci.yml`) runs on every pull request and on every
push to `main`, on `ubuntu-latest`. A new push to a pull request cancels that
pull request's older run. Each push to `main` gets its own run, so every
commit on `main` has a result.

- The `Nix (Linux)` job runs `bin/dot check`, which runs `nix fmt -- --check`,
  the scripts in `checks/`, actionlint, and
  `nix flake check --all-systems --no-build`.
  With `--all-systems --no-build`, Nix evaluates the nix-darwin systems for
  `austinb` and `beyaoju` without building them.
- The same job then runs `nix flake check`, which builds the `x86_64-linux`
  checks: the Omarchy activation package (`checks.x86_64-linux.omarchy`),
  one check for each script in `checks/`, and `checks.x86_64-linux.config`.
- The `Omarchy E2E (Linux)` job runs `bin/apply-omarchy` as the runner's own
  account, `runner`, so it builds and activates `lib.mkOmarchyHome "runner"`.
  It then runs `bin/dot doctor`, with nixpkgs' Ghostty on `PATH` in place of
  the one Omarchy installs, and applies again to confirm the second apply
  adds no Home Manager generation.
- The `ShellCheck` job verifies the ShellCheck 0.12.0 download against a
  pinned SHA-256, then checks `bin/dot`, `bin/apply-macos`,
  `bin/apply-omarchy`, and `bin/lib/common.sh`.
- The `StyLua` job runs StyLua 2.6.0 as `stylua --check config/` with the
  root `stylua.toml`.

**macOS E2E (user-agnostic)** (`.github/workflows/macos-e2e-agnostic.yml`)
runs on `macos-latest` from the Actions tab and on pull requests that touch
`flake.nix`, `flake.lock`, `hosts/macos.nix`, `modules/home.nix`, `bin/`,
`config/`, or the workflow file. It runs `bin/apply-macos` as the runner's
console user, `runner`, then checks the new system, the Ghostty links, that
Ghostty accepts the linked config, and the Spotlight shortcut that activation
turns off.

**macOS** (`.github/workflows/macos.yml`) builds every
`darwinConfigurations.<account>.system` on `macos-latest`. It reads the
account names from `darwinConfigurations`, which today are `austinb` and
`beyaoju`, so a new entry in `users.macos` is built without editing the
workflow. It runs only from the Actions tab. Pull requests that touch the
Mac configuration already build and apply a darwin system in the
user-agnostic workflow.

**Update flake.lock** (`.github/workflows/update-flake-lock.yml`) runs every
Monday at 09:00 UTC and from the Actions tab. It updates the lockfile and
opens a pull request with `GITHUB_TOKEN`. That needs **Allow GitHub Actions to
create and approve pull requests** turned on under Settings → Actions →
General → Workflow permissions. GitHub holds CI on a pull request opened with
`GITHUB_TOKEN` until someone with write access selects **Approve workflows to
run** on it.

Run the same Linux checks from a checkout:

```sh
bin/dot check
nix flake check
shellcheck bin/dot bin/apply-macos bin/apply-omarchy bin/lib/common.sh
stylua --check config/
```

On a Mac, the system closure for the current account is:

```sh
nix build --no-link ".#darwinConfigurations.$(id -un).system"
```

## Advanced usage

### Selective installation

Build without changing the active generation:

```sh
nix build --no-link ".#darwinConfigurations.$(id -un).system"
nix build --no-link .#homeConfigurations.omarchy.activationPackage
```

### Updating Herdr

Update only the Omarchy Herdr input after changing its release tag in
`flake.nix`:

```sh
nix flake update herdr
```

On macOS, Herdr comes from Homebrew Core. Upgrade it deliberately with
`brew upgrade herdr`, validate it, and confirm the selected version before
committing any related configuration change. Homebrew formula resolution is
not pinned by `flake.lock`, so a fresh Mac may install a newer Herdr release
than an existing Mac. Automatic upgrades remain disabled.

## Acknowledgements

The macOS layout, nix-homebrew integration, and out-of-store linking approach
were informed by [kunchenguid/dotfiles](https://github.com/kunchenguid/dotfiles).
This repository keeps a separate Omarchy host and shared Home Manager module so
the same authored configuration works across both operating systems.

The `dot` command, the shared agent skills directory, and the layout of this
README were informed by
[dmmulroy/.dotfiles](https://github.com/dmmulroy/.dotfiles), adapted here to a
Nix flake and Home Manager links.
