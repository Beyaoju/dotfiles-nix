# dotfiles

Personal Neovim and Herdr configuration managed with
[chezmoi](https://www.chezmoi.io/). This repository is shared between macOS and
Arch Linux, including Omarchy.

## What is managed

| Chezmoi source | Installed path |
| --- | --- |
| `dot_config/nvim/` | `~/.config/nvim/` |
| `dot_config/herdr/config.toml` | `~/.config/herdr/config.toml` |

Herdr logs, sockets, sessions, and generated plugin state are deliberately
excluded. Each machine keeps its own workspaces and runtime state.

With chezmoi's default `file` mode, it installs regular files rather than links
into this repository. Changes made in `~/.config` must therefore be captured
with `chezmoi re-add` before committing.

Only one dotfile manager should own these paths. Disable matching Home Manager,
Nix, GNU Stow, or other dotfile-manager entries before applying this repo.

## Publish the repository

Create an empty private or public repository on your Git host, then connect and
push this local repository. Substitute its Git URL for `<repo-url>` throughout
this guide.

```sh
cd "$(chezmoi source-path)"
git remote add origin <repo-url>
git push -u origin main
```

For example, an SSH URL for GitHub looks like
`git@github.com:<username>/dotfiles.git`.

## Set up macOS

### 1. Install the tools

Install [Homebrew](https://brew.sh/) first if it is not already available, then
run:

```sh
brew install chezmoi neovim herdr ripgrep lazygit
```

The Neovim configuration expects a Nerd Font. It also uses `prettier` for
JavaScript, TypeScript, JSON, CSS, and HTML formatting when `prettier` is
available on `PATH`.

### 2. Initialize safely

Clone the source without changing the existing files in your home directory:

```sh
chezmoi init <repo-url>
```

Review exactly what will change, then apply it:

```sh
chezmoi diff
chezmoi apply
```

On a fresh machine where no existing config needs review, initialization and
application can be combined:

```sh
chezmoi init --apply <repo-url>
```

### 3. Verify macOS

```sh
chezmoi status
chezmoi verify
herdr config check
nvim --headless '+qa'
```

An empty `chezmoi status` means the installed files already match the source.
The first Neovim launch needs network access while `lazy.nvim` downloads the
pinned plugins.

## Set up Arch Linux or Omarchy

### 1. Install the tools

Chezmoi is available from Arch's official repositories:

```sh
sudo pacman -S --needed chezmoi git neovim ripgrep lazygit wl-clipboard
```

Omarchy may already supply a Nerd Font and some of these developer tools.
Install any missing language runtimes needed by your projects. Neovim's Mason
plugins install configured language servers on first use, while formatting
still expects `prettier` on `PATH`.

Install Herdr using its official Linux installer:

```sh
curl -fsSL https://herdr.dev/install.sh | sh
```

Review the installer before running it if you do not already trust the script.
Make sure the installation directory it reports is on `PATH`.

### 2. Initialize safely

```sh
chezmoi init <repo-url>
chezmoi diff
chezmoi apply
```

For a fresh Omarchy installation, the shorter form is:

```sh
chezmoi init --apply <repo-url>
```

### 3. Verify Arch

```sh
chezmoi status
chezmoi verify
herdr config check
nvim --headless '+qa'
```

`wl-clipboard` provides Neovim's system clipboard integration under Wayland.

## Daily workflow

### Edit on either machine

Edit the live files normally:

```sh
nvim ~/.config/nvim
nvim ~/.config/herdr/config.toml
```

Capture all changed managed files back into the chezmoi source:

```sh
chezmoi re-add
```

Inspect, commit, and push:

```sh
chezmoi cd
git diff
git add .
git commit -m "Update dotfiles"
git push
exit
```

`chezmoi re-add` only updates files that are already managed. It does not add
Herdr's unmanaged logs, sockets, or session data.

### Pull changes onto the other machine

Check for unrecorded local edits first:

```sh
chezmoi diff
```

If the diff contains changes you want to keep, run `chezmoi re-add`, commit,
and push them before updating. Then pull the repository and apply its desired
state in one command:

```sh
chezmoi update
```

`chezmoi update` performs the equivalent of a Git pull in the source repository
followed by `chezmoi apply`.

### Preview or apply selected config

Preview every pending change:

```sh
chezmoi diff
chezmoi apply --dry-run --verbose
```

Apply only Neovim or Herdr:

```sh
chezmoi apply ~/.config/nvim
chezmoi apply ~/.config/herdr/config.toml
```

Edit a managed source file directly and immediately apply it:

```sh
chezmoi edit --apply ~/.config/herdr/config.toml
```

## Add another config

Add a file or directory from the home directory, inspect the generated source,
then commit it:

```sh
chezmoi add ~/.config/example
chezmoi cd
git status
git add .
git diff --staged
```

Before adding application directories, identify and exclude caches,
credentials, logs, sockets, databases, and machine-specific runtime state.

## Troubleshooting

Show the source repository location:

```sh
chezmoi source-path
```

Check the installation and environment:

```sh
chezmoi doctor
```

Restore a locally edited managed file to the repository version:

```sh
chezmoi diff ~/.config/herdr/config.toml
chezmoi apply ~/.config/herdr/config.toml
```

If `chezmoi status` reports that `~/.config/nvim` or `~/.config/herdr` changed
type, another dotfile manager may have replaced the directory with a symlink.
Disable that competing declaration and run `chezmoi apply` again.
