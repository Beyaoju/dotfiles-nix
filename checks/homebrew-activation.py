#!/usr/bin/env python3
"""Homebrew activation never touches unrelated formulae.

`dot apply` runs Homebrew's bundle step. With autoUpdate, upgrade, or cleanup
on, every apply would update or remove formulae this repository does not name.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

REQUIRED = {"autoUpdate": "false", "upgrade": "false", "cleanup": '"none"'}


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def nix_files(root: Path) -> list[Path]:
    return sorted(
        path for pattern in ("*.nix", "hosts/*.nix", "modules/*.nix") for path in root.glob(pattern)
    )


def main() -> None:
    root = repo_root()
    errors: list[str] = []
    found: dict[str, list[str]] = {}

    for path in nix_files(root):
        text = re.sub(r"#.*", "", path.read_text())
        for block in re.finditer(r"\bonActivation\s*=\s*\{([^}]*)\}", text):
            for key, value in re.findall(r"(\w+)\s*=\s*([^;]+);", block.group(1)):
                found.setdefault(key, []).append(value.strip())
        for key, value in re.findall(r"\bonActivation\.(\w+)\s*=\s*([^;]+);", text):
            found.setdefault(key, []).append(value.strip())

    for key, want in REQUIRED.items():
        values = found.get(key, [])
        if values != [want]:
            shown = ", ".join(values) if values else "unset"
            errors.append(
                f"homebrew.onActivation.{key} is {shown}. Set it to {want} "
                "exactly once in hosts/macos.nix. With it on, every dot apply "
                "updates or removes Homebrew formulae this repository does not "
                "name."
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
