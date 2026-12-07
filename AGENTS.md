# Agent guide

`flake.nix` builds two hosts from `modules/home.nix`: `macos` (nix-darwin with Homebrew) and `omarchy` (standalone Home Manager). `README.md` explains each decision.

- `dot apply`, `dot update`, and `dot edit` are for the user. Never run them.
- Files under `config/` and `agents/skills/` are linked out of the Nix store, so an edit there is live at once. A change to packages, modules, or the set of linked files needs `dot apply`.
- On macOS, install from Homebrew (`homebrew.brews` or `homebrew.casks` in `hosts/macos.nix`) when it is the natural source, as it is for Ghostty and Herdr.
- `nix flake update` moves every input. Review `git diff -- flake.lock` before committing a bump.

## Verify

1. After a Nix change, run `dot check`. The change is not done until it passes.
2. Ask the user to run `dot apply` on each host the change affects.
3. After an apply or a config-only change, run `dot doctor`. It exits 1 on failure.
