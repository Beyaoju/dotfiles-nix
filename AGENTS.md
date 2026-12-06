# Agent guide

This repository declares one development environment for two hosts. `macos` is
an Apple Silicon Mac running nix-darwin with Home Manager embedded. `omarchy` is
an x86_64 Arch Linux machine running standalone Home Manager. `flake.nix`
defines both, and both import `modules/home.nix`. Home Manager links each
authored config file out of the Nix store, so `~/.config/nvim` and the other
targets point straight into `~/.dotfiles`. A config-only edit takes effect at
once, without `dot apply`. A change to packages, modules, or the set of linked
files needs `dot apply`. `README.md` explains each decision in more depth.

## Structure

```text
.
├── flake.nix              # inputs, host users, outputs, checks, formatter
├── hosts/
│   ├── macos.nix          # nix-darwin, Homebrew, macOS defaults
│   └── omarchy.nix
├── modules/home.nix       # shared packages, programs, and links
├── bin/
│   ├── dot                # the dot CLI
│   ├── apply-macos        # dot apply backend for macOS
│   ├── apply-omarchy      # dot apply backend for Omarchy
│   └── lib/common.sh
├── config/                # authored configs, linked into ~/.config
│   ├── ghostty/
│   ├── herdr/config.toml
│   ├── nvim/
│   ├── rex/init.lua
│   └── starship.toml
└── agents/skills/<name>/  # linked into ~/.agents/skills and ~/.claude/skills
```

## Where to look

| Task | Location |
| --- | --- |
| Package for both hosts | `home.packages` in `modules/home.nix` |
| Homebrew formula or cask | `homebrew.brews` or `homebrew.casks` in `hosts/macos.nix` |
| macOS defaults or Tinycast shortcuts | `system.defaults` in `hosts/macos.nix` |
| Neovim plugin | `config/nvim/lua/plugins/<name>.lua` |
| Treesitter language | `treesitterLanguages` in `modules/home.nix` |
| Herdr | `config/herdr/config.toml` |
| Rex | `config/rex/init.lua` |
| Ghostty key that both builds accept | `config/ghostty/config` |
| Ghostty key for one platform | `config/ghostty/macos.conf` or `config/ghostty/omarchy.conf` |
| Starship prompt | `config/starship.toml` |
| Agent skill | `agents/skills/<name>/SKILL.md` |
| New managed config file | `home.file` in `modules/home.nix`, with `mkOutOfStoreSymlink` |
| The `dot` CLI | `bin/dot` |

## Commands

```sh
./bin/dot apply  # first activation, before dot is on PATH
dot apply        # build and activate this host. Asks for sudo on macOS.
dot update       # git pull --ff-only, then dot apply
dot check        # nix fmt -- --check, repo invariants, then nix flake check. Changes nothing.
dot doctor       # check links, tool configs, PATH, and skills. Exits 1 on failure.
dot edit         # open the repository in $EDITOR
dot help         # print usage, the same as dot with no arguments
```

`dot apply`, `dot update`, and `dot edit` are for the user. Never run them.

## Conventions

- Put a Ghostty key in `config/ghostty/config` only when both hosts' Ghostty builds accept it. Ghostty treats an unknown key as a hard error and does not start, so a key that one build lacks goes in `macos.conf` or `omarchy.conf`. `checks/ghostty-keys.py` rejects a `macos-`, `linux-`, or `gtk-` key in the shared file, and a macOS theme name other than `Catppuccin Mocha`.
- On Omarchy, Ghostty colours come from the generated theme. Include `~/.local/state/omarchy/current/theme/ghostty.conf` (Omarchy 4.0 and later) and `~/.config/omarchy/current/theme/ghostty.conf` (Omarchy 3.8 and earlier). Both includes stay optional, with the newer path last. Do not pin a palette in `omarchy.conf`.
- `dot apply` builds `lib.mkDarwin` or `lib.mkOmarchyHome` for `id -un`, so any account can apply without an edit. `users.macos` in `flake.nix` (`austinb` and `beyaoju`) lists the named outputs CI builds. Add an account to the list; do not replace one account with another.
- Put a package in `home.packages`, or in its `lib.optionals pkgs.stdenv.isLinux` list when only Omarchy needs it. Use `homebrew.brews` or `homebrew.casks` when Homebrew is the natural source on macOS, as it is for Ghostty and for Herdr's Homebrew Core bottle.
- Keep Apple's system Git on macOS. It honors system-managed certificate authorities, which is why `pkgs.git` sits in the Linux-only list.
- Write GitHub inputs as `git+https://github.com/<owner>/<repo>?ref=...&shallow=1`. Managed networks block the archive downloads that `github:` URLs use.
- Manage only authored files. Herdr keeps logs, sockets, sessions, and plugins under `~/.config/herdr`, and Rex writes `ssh_config` and `terminfo-hosts` beside `init.lua`. Link single files for those tools, never the whole directory.
- On macOS, keep machine-specific shell settings in the untracked `~/.zshrc.local` and `~/.zshenv.local`.
- In Neovim, return one lazy.nvim spec per file in `lua/plugins/`. Add treesitter languages to `treesitterLanguages`, because `:TSInstall` fails behind the managed network.

## Anti-patterns

- Editing a managed target through its live path, such as `~/.config/starship.toml`. It is a link into this repository, so edit `config/starship.toml` and review the change with `git diff`.
- Adding a `.nix` file or a skill directory without `git add`. Nix evaluates the flake from the files git tracks, so `dot check` and `dot apply` cannot see an untracked file. Staging is enough. A commit is not needed.
- Copying a tool-managed skill into `agents/skills/`. The `plannotator` skills, `visual-explainer`, `rex` from `rex skill setup`, and the `twg` skills are examples. Their own tools install and update them, so they stay local and untracked.
- Turning on Homebrew `onActivation` updates, upgrades, or cleanup. They stay off so activation never changes unrelated formulae.
- Committing a `flake.lock` bump without checking it. `nix flake update` moves every input. Review `git diff -- flake.lock`, run `dot check`, and have the user run `dot apply` on each host the bump affects.

## Verify

1. After any Nix change, run `dot check`. The change is not done until it passes.
2. Ask the user to run `dot apply`. Activation asks for sudo on macOS and switches the live environment on both hosts. `dot update` also pulls into a tree that may hold your uncommitted edits.
3. After the user applies, run `dot doctor`. It exits 1 if any check fails.
4. A config-only change needs no apply. Run `dot doctor`, which runs `nvim --headless '+qa'`, `herdr config check`, and on macOS `rex config check`.
