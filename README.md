# dotfiles

Declarative development environment shared between an Apple Silicon Mac and an
x86_64 Omarchy machine.

- macOS uses nix-darwin with Home Manager embedded as a module.
- Omarchy uses standalone Home Manager on top of Arch Linux.
- Both hosts import the same Home Manager module for packages and dotfiles.
- `flake.lock` pins every upstream input for reproducible rebuilds.

## Architecture

```text
flake.nix
├── darwinConfigurations.macos
│   ├── hosts/macos.nix
│   ├── nix-homebrew
│   └── modules/home.nix
└── homeConfigurations.omarchy
    ├── hosts/omarchy.nix
    └── modules/home.nix

modules/home.nix
├── shared packages
├── Neovim
├── Herdr
└── shared config files
```

| Output | Platform | Activation |
| --- | --- | --- |
| `macos` | `aarch64-darwin` | `./bin/apply` |
| `omarchy` | `x86_64-linux` | `./bin/apply` |

Host identities are declared separately in `flake.nix`: `austinb` for macOS
and `beyaoju` for Omarchy. The apply scripts verify the current platform and,
on Omarchy, the current username before changing anything.

## Managed state

Shared Home Manager installs:

- Neovim
- Starship, with zsh on macOS for autosuggestions and syntax highlighting
- ripgrep, fd, fzf, jq, and lazygit
- Node.js and Prettier
- Download tools required by `lazy.nvim` and Mason
- Git, Herdr `v0.8.0`, Hack Nerd Font, and `wl-clipboard` on Linux
- The Rex CLI on `PATH` on macOS

On macOS, nix-homebrew installs or adopts Homebrew, and nix-darwin declares the
brews and casks that should stay consistent across machines. Homebrew is a
deliberate package-management layer here, not a workaround for any single
package: put a formula or cask in `homebrew.brews` or `homebrew.casks` in
`hosts/macos.nix` when Homebrew is the natural source for it.

Herdr is one such entry, installed from its official Homebrew Core bottle
because that avoids source-only Rust dependencies some managed networks block.
The Homebrew activation is idempotent and does not automatically update or
remove unrelated formulae. Apple's system Git remains in use on macOS so it can
honor system-managed certificate authorities.

Home Manager links:

- `~/.dotfiles/config/nvim/` to `~/.config/nvim`
- `~/.dotfiles/config/herdr/config.toml` to `~/.config/herdr/config.toml`
- `~/.dotfiles/config/rex/init.lua` to `~/.config/rex/init.lua`
- `~/.dotfiles/config/starship.toml` to `~/.config/starship.toml`
- `~/.dotfiles/config/ghostty/config` to `~/.config/ghostty/config`
- One of `~/.dotfiles/config/ghostty/{macos,omarchy}.conf` to
  `~/.config/ghostty/platform.conf`

Ghostty is configured but never installed by this module. macOS gets it from
the `ghostty` cask in `hosts/macos.nix`; Omarchy keeps the copy its own
packages provide, so the two hosts can run different Ghostty versions.

That is also why the configuration is split. Ghostty rejects an unknown key
as a hard error rather than warning about it, so a key one platform's build
does not recognise would stop the terminal from starting. `config/ghostty/config`
holds only keys both builds share and ends with `config-file = ?platform.conf`,
which resolves relative to the file's own directory. `modules/home.nix` links
exactly one platform file there.

The platform files also settle who owns the colours. macOS pins Catppuccin
Mocha directly. Omarchy instead includes
`~/.config/omarchy/current/theme/ghostty.conf`, so the terminal follows
`omarchy-theme-set` and stays in step with Hyprland and Waybar rather than
clashing with them after a theme switch. That include is optional, so a
missing or renamed theme file leaves Ghostty on its built-in colours instead
of breaking startup.

Zsh keeps the conventional `~/.zshrc`, `~/.zprofile`, and `~/.zshenv` rather
than the `~/.config/zsh` location `xdg.enable` would otherwise select.

`~/.dotfiles` is a stable alias for the repository. `./bin/apply` creates it as
a symbolic link to the current checkout when it does not exist, so the actual
clone can live anywhere. If that path already points somewhere else, activation
stops with an error rather than replacing it.

Herdr logs, sockets, sessions, plugins, and workspace state remain local and
writable under `~/.config/herdr`. Only its authored `config.toml` is managed.

Rex is configured but never installed by this module. It has no Homebrew cask,
so Rex.app is downloaded from superlogical once and then updates itself. Its
`rex` CLI ships inside the app's server bundle, and `rex server install` does
not yet cover macOS, so Home Manager adds that bundle's
`Versions/Current/.../MacOS` directory to `PATH`, the same directory Rex
exports to its own terminals as `REX_BIN_DIR`. Rex writes `ssh_config` and `terminfo-hosts` beside its config,
so only the authored `init.lua` is managed.

Neovim itself and its supporting command-line tools come from Nix. The current
Neovim configuration intentionally keeps `lazy.nvim` and Mason, so the first
launch downloads pinned plugins and configured language servers into Neovim's
user data directory. `config/nvim/lazy-lock.json` pins plugin revisions.

## Repository layout

```text
.
├── bin/
│   ├── apply
│   ├── apply-macos
│   ├── apply-omarchy
│   └── lib/common.sh
├── config/
│   ├── ghostty/
│   │   ├── config
│   │   ├── macos.conf
│   │   └── omarchy.conf
│   ├── herdr/config.toml
│   ├── nvim/
│   ├── rex/init.lua
│   └── starship.toml
├── hosts/
│   ├── macos.nix
│   └── omarchy.nix
├── modules/home.nix
├── flake.nix
└── flake.lock
```

These are out-of-store links, so editing either path edits the repository
directly. Config-only changes take effect without a Home Manager switch.
Package and system changes still create a new immutable generation when
activated.

GitHub inputs use Git transport because some managed networks block archive
downloads while allowing normal repository fetches.

## Prerequisite: install Nix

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

## macOS setup

### 1. Clone the repository anywhere

Apple's Git comes with the Xcode Command Line Tools. If `git` is unavailable,
run `xcode-select --install` and complete Apple's installer first.

```sh
git clone <repo-url> ~/src/dotfiles
cd ~/src/dotfiles
```

The location is not significant. The first apply creates `~/.dotfiles` as a
stable alias for this checkout.

### 2. Optionally evaluate and build without activating

```sh
nix flake check --all-systems --no-build
nix build --no-link .#darwinConfigurations.macos.system
```

Nothing under `/etc` or `~/.config` changes during these checks.

### 3. Apply the configuration

The apply script builds as your user, then requests administrator access only
to update the system profile and activate the already built closure. Keeping
network fetches outside the administrator phase also preserves system-managed
certificate trust:

```sh
./bin/apply
```

Home Manager uses the backup suffix `hm-backup` during activation. If an
unmanaged destination already exists, it is preserved instead of silently
overwritten.

### 4. Apply later macOS changes

```sh
cd ~/.dotfiles
./bin/apply
```

## Omarchy setup

### 1. Clone the repository anywhere

Install Git with pacman first if Omarchy does not already provide it:

```sh
sudo pacman -S --needed git
git clone <repo-url> ~/src/dotfiles
cd ~/src/dotfiles
```

The apply script expects the current Omarchy user to be `beyaoju`, matching the
declaration in `flake.nix`.

### 2. Optionally evaluate without activating

```sh
nix flake check --all-systems --no-build
```

### 3. Apply the standalone Home Manager configuration

Run the same command used on macOS:

```sh
./bin/apply
```

The script verifies Linux and the `beyaoju` account, creates the stable
`~/.dotfiles` alias, builds the pinned Home Manager generation, preserves
colliding files with the suffix `hm-backup`, and activates it. The first build
can take time because Herdr is built from its pinned source. The shared module
also installs the `home-manager` command into the user profile.

### 4. Apply later Omarchy changes

```sh
cd ~/.dotfiles
./bin/apply
```

## Daily workflow

Edit the repository and review the change:

```sh
cd ~/.dotfiles
nvim config/nvim
nvim config/herdr/config.toml
git diff
```

Format and evaluate the Nix configuration:

```sh
nix fmt -- flake.nix hosts/macos.nix hosts/omarchy.nix modules/home.nix
nix flake check --all-systems --no-build
```

Apply on either machine:

```sh
./bin/apply
```

For package or module changes, commit only after the relevant host activates
successfully. Config-only changes do not require activation:

```sh
git add .
git commit -m "Update home configuration"
git push
```

### Update Neovim plugins

The active configuration points directly into the repository. Start Neovim and
update plugins normally:

```sh
cd ~/.dotfiles
nvim
```

Run `:Lazy update`, close Neovim, review `config/nvim/lazy-lock.json`, and
commit the intentional revision changes. No Home Manager activation is needed
for the updated lockfile.

## Updating pinned inputs

Update all inputs explicitly, inspect the lockfile, build, and activate:

```sh
cd ~/.dotfiles
nix flake update
git diff -- flake.lock
nix flake check --all-systems --no-build
```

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

## Verification

After activation, verify that the Nix profile owns the programs and the managed
configuration matches the active generation:

```sh
command -v nvim
command -v herdr
nvim --headless '+qa'
herdr config check
```

On macOS, `nvim` should resolve to `/etc/profiles/per-user/<username>/bin/nvim`,
while `herdr` should resolve to `/opt/homebrew/bin/herdr`. On Omarchy, both
should resolve through the Nix user profile. Remove a duplicate Homebrew
Neovim only after the Nix-managed version passes these checks.

On macOS, once Rex.app is installed, `rex` should resolve inside its server
bundle and read its config through the managed link:

```sh
command -v rex
rex config check
```

## Troubleshooting

Show the available flake outputs:

```sh
nix flake show
```

Build without changing the active generation:

```sh
nix build --no-link .#darwinConfigurations.macos.system
nix build --no-link .#homeConfigurations.omarchy.activationPackage
```

If activation reports a file collision, inspect the destination and any
adjacent `hm-backup` file before proceeding. Do not delete Herdr runtime files
when resolving a collision. Its managed boundary is only `config.toml`.

If `./bin/apply` reports that `~/.dotfiles` points somewhere else, inspect it
before changing anything:

```sh
ls -ld ~/.dotfiles
readlink ~/.dotfiles
```

The script intentionally does not replace an existing file, directory, or
unrelated symbolic link at that path.

## Acknowledgements

The macOS layout, nix-homebrew integration, and out-of-store linking approach
were informed by [kunchenguid/dotfiles](https://github.com/kunchenguid/dotfiles).
This repository keeps a separate Omarchy host and shared Home Manager module so
the same authored configuration works across both operating systems.
