#!/usr/bin/env python3
"""Nothing fetches a GitHub archive.

Managed networks block the archive downloads that `github:` flake URLs and
nvim-treesitter's installer use (6e8e4a6). Inputs use Git transport instead,
and Nix builds the treesitter grammars listed in modules/home.nix.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def strip_lua_comments(text: str) -> str:
    kept = []
    for line in text.splitlines(keepends=True):
        quote = None
        for index, char in enumerate(line):
            if quote:
                if char == quote:
                    quote = None
            elif char in ("'", '"'):
                quote = char
            elif line.startswith("--", index):
                line = line[:index] + ("\n" if line.endswith("\n") else "")
                break
        kept.append(line)
    return "".join(kept)


def main() -> None:
    root = repo_root()
    errors: list[str] = []

    lock_path = root / "flake.lock"
    if not lock_path.is_file():
        finish([f"Missing {lock_path}. Restore flake.lock."])
    nodes = json.loads(lock_path.read_text())["nodes"]
    for name, node in sorted(nodes.items()):
        for field in ("original", "locked"):
            ref = node.get(field)
            if ref is None:
                continue
            if ref.get("type") != "git" or not ref.get("shallow"):
                errors.append(
                    f"flake.lock input {name} is fetched as {ref.get('type')!r}"
                    f"{'' if ref.get('shallow') else ' without shallow'}. "
                    "Managed networks block the GitHub archive downloads that "
                    "github: and tarball inputs use. Write it in flake.nix as "
                    "git+https://github.com/<owner>/<repo>?ref=...&shallow=1, "
                    "or make a transitive input follow one that is."
                )
                break

    for path in sorted((root / "config" / "nvim").rglob("*.lua")):
        code = strip_lua_comments(path.read_text())
        match = re.search(r"TSInstall|TSUpdate|nvim-treesitter['\"]?\)?\.install", code)
        if match:
            errors.append(
                f"{path.relative_to(root)} calls {match.group(0)}. nvim-treesitter's "
                "installer downloads GitHub source tarballs, which managed "
                "networks block. Add the language to treesitterLanguages in "
                "modules/home.nix and Nix builds it."
            )

    finish(errors)


def finish(errors: list[str]) -> None:
    if errors:
        for error in errors:
            print(error, file=sys.stderr)
            print(file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
