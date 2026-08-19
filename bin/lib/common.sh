#!/usr/bin/env bash

require_platform() {
  local expected=$1
  local actual
  actual=$(uname -s)

  if [[ "$actual" != "$expected" ]]; then
    printf 'This command requires %s, but detected %s.\n' "$expected" "$actual" >&2
    return 1
  fi
}

require_nix() {
  if command -v nix >/dev/null 2>&1; then
    return
  fi

  if [[ -x /nix/var/nix/profiles/default/bin/nix ]]; then
    export PATH="/nix/var/nix/profiles/default/bin:$PATH"
    return
  fi

  printf 'Nix is required. Install Determinate Nix, open a new shell, and retry.\n' >&2
  return 1
}

ensure_dotfiles_link() {
  local repo_dir=$1
  local link_path="$HOME/.dotfiles"
  local linked_dir

  repo_dir=$(cd -- "$repo_dir" && pwd -P)

  if [[ -d "$link_path" ]]; then
    linked_dir=$(cd -- "$link_path" && pwd -P)
    if [[ "$linked_dir" == "$repo_dir" ]]; then
      return
    fi
  fi

  if [[ -e "$link_path" || -L "$link_path" ]]; then
    printf '%s already exists and does not point to %s.\n' "$link_path" "$repo_dir" >&2
    printf 'Move it aside or update it deliberately, then retry.\n' >&2
    return 1
  fi

  ln -s "$repo_dir" "$link_path"
  printf 'Linked %s -> %s\n' "$link_path" "$repo_dir"
}
