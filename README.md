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
| `macos` | `aarch64-darwin` | `./bin/apply-macos` |
| `omarchy` | `x86_64-linux` | `home-manager switch` |

The username is declared once in `flake.nix`. Change it there before the first
activation if the Omarchy username is not `austinb`.

## Managed state

Shared Home Manager installs:

- Neovim
- ripgrep, fd, fzf, jq, and lazygit
- Node.js and Prettier
- Download tools required by `lazy.nvim` and Mason
- Git, Herdr `v0.8.0`, Hack Nerd Font, and `wl-clipboard` on Linux

On macOS, nix-homebrew installs or adopts Homebrew, then nix-darwin manages
Herdr through its official Homebrew Core bottle. This avoids source-only Rust
dependencies that some managed networks block. The Homebrew activation is
idempotent and does not automatically update or remove unrelated formulae.
Apple's system Git remains in use on macOS so it can honor system-managed
certificate authorities.

Home Manager links:

- `~/dotfiles/config/nvim/` to `~/.config/nvim`
- `~/dotfiles/config/herdr/config.toml` to `~/.config/herdr/config.toml`

Herdr logs, sockets, sessions, plugins, and workspace state remain local and
writable under `~/.config/herdr`. Only its authored `config.toml` is managed.

Neovim itself and its supporting command-line tools come from Nix. The current
Neovim configuration intentionally keeps `lazy.nvim` and Mason, so the first
launch downloads pinned plugins and configured language servers into Neovim's
user data directory. `config/nvim/lazy-lock.json` pins plugin revisions.

## Repository layout

```text
.
├── bin/apply-macos
├── config/
│   ├── herdr/config.toml
│   └── nvim/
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

### 1. Clone the repository

Apple's Git comes with the Xcode Command Line Tools. If `git` is unavailable,
run `xcode-select --install` and complete Apple's installer first.

```sh
git clone <repo-url> ~/dotfiles
cd ~/dotfiles
```

### 2. Evaluate and build without activating

```sh
nix flake check --all-systems --no-build
nix build --no-link .#darwinConfigurations.macos.system
```

Nothing under `/etc` or `~/.config` changes during these checks.

### 3. Perform the first nix-darwin activation

The apply script builds as your user, then requests administrator access only
to update the system profile and activate the already built closure. Keeping
network fetches outside the administrator phase also preserves system-managed
certificate trust:

```sh
./bin/apply-macos
```

Home Manager uses the backup suffix `hm-backup` during activation. If an
unmanaged destination already exists, it is preserved instead of silently
overwritten.

### 4. Apply later macOS changes

```sh
cd ~/dotfiles
./bin/apply-macos
```

## Omarchy setup

### 1. Clone the repository

Install Git with pacman first if Omarchy does not already provide it:

```sh
sudo pacman -S --needed git
git clone <repo-url> ~/dotfiles
cd ~/dotfiles
```

### 2. Evaluate and build without activating

```sh
nix flake check --all-systems --no-build
nix build --no-link .#homeConfigurations.omarchy.activationPackage
```

The Omarchy build can take time on the first run because Herdr is built from
its pinned source.

### 3. Perform the first standalone Home Manager activation

```sh
nix build --out-link result-home-manager \
  .#homeConfigurations.omarchy.activationPackage
./result-home-manager/activate
```

The shared module installs the `home-manager` command into the user profile.

### 4. Apply later Omarchy changes

```sh
cd ~/dotfiles
home-manager switch --flake .#omarchy
```

## Daily workflow

Edit the repository and review the change:

```sh
cd ~/dotfiles
nvim config/nvim
nvim config/herdr/config.toml
git diff
```

Format and evaluate the Nix configuration:

```sh
nix fmt -- flake.nix hosts/macos.nix hosts/omarchy.nix modules/home.nix
nix flake check --all-systems --no-build
```

Apply on macOS:

```sh
./bin/apply-macos
```

Apply on Omarchy:

```sh
home-manager switch --flake .#omarchy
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
cd ~/dotfiles
nvim
```

Run `:Lazy update`, close Neovim, review `config/nvim/lazy-lock.json`, and
commit the intentional revision changes. No Home Manager activation is needed
for the updated lockfile.

## Updating pinned inputs

Update all inputs explicitly, inspect the lockfile, build, and activate:

```sh
cd ~/dotfiles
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
while `herdr` should resolve to `/opt/homebrew/bin/herdr`. Remove a duplicate
Homebrew Neovim only after the Nix-managed version passes these checks.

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

## Acknowledgements

The macOS layout, nix-homebrew integration, and out-of-store linking approach
were informed by [kunchenguid/dotfiles](https://github.com/kunchenguid/dotfiles).
This repository keeps a separate Omarchy host and shared Home Manager module so
the same authored configuration works across both operating systems.
