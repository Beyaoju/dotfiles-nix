# dotfiles

Personal Neovim and Herdr configuration managed by
[chezmoi](https://www.chezmoi.io/). The same source works on macOS and Arch
Linux, including Omarchy.

## Managed files

- `~/.config/nvim/`
- `~/.config/herdr/config.toml`

Herdr logs, sockets, sessions, and generated plugin state are deliberately not
managed. Each machine keeps its own runtime state.

Only chezmoi should own these managed paths. Disable matching Home Manager,
Nix, GNU Stow, or other dotfile-manager entries before applying this repo.

## Bootstrap a machine

First publish this repository to a private or public Git remote. Substitute its
URL for `<repo-url>` below.

On macOS:

```sh
brew install chezmoi neovim herdr ripgrep lazygit
chezmoi init --apply <repo-url>
```

On Arch Linux or Omarchy:

```sh
sudo pacman -S --needed chezmoi git neovim ripgrep lazygit wl-clipboard
curl -fsSL https://herdr.dev/install.sh | sh
chezmoi init --apply <repo-url>
```

Review the Herdr installer before running it if you do not already trust its
official installation script.

The Neovim setup expects a Nerd Font. Formatting JavaScript, TypeScript, JSON,
CSS, and HTML also requires `prettier` to be available on `PATH`.

## Daily workflow

After editing either live config, capture all managed changes and inspect them:

```sh
chezmoi re-add
chezmoi cd
git diff
```

Commit and push from the chezmoi source directory:

```sh
git add .
git commit -m "Update dotfiles"
git push
exit
```

Pull and apply changes on the other machine:

```sh
chezmoi update
```

Before applying, preview target changes with `chezmoi diff`. Add another config
later with `chezmoi add ~/.config/example`.

## Add the first remote

After creating an empty remote repository:

```sh
cd "$(chezmoi source-path)"
git remote add origin <repo-url>
git push -u origin main
```
