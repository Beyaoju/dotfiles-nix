#!/usr/bin/env python3
"""macOS keeps Apple's system Git.

Apple's Git honors system-managed certificate authorities, which a managed
network's TLS inspection needs. pkgs.git sits in the Linux-only package list
for that reason, and Homebrew does not install git either.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

LINUX_ONLY = re.compile(r"lib\.optionals\s+pkgs\.stdenv\.isLinux\s*\[")
REASON = (
    "macOS keeps Apple's system Git, which honors system-managed certificate "
    "authorities."
)


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def linux_spans(text: str) -> list[tuple[int, int]]:
    spans = []
    for match in LINUX_ONLY.finditer(text):
        depth = 0
        for index in range(match.end() - 1, len(text)):
            if text[index] == "[":
                depth += 1
            elif text[index] == "]":
                depth -= 1
                if depth == 0:
                    spans.append((match.end(), index))
                    break
    return spans


def uncommented(path: Path) -> str:
    return re.sub(r"#.*", "", path.read_text())


def main() -> None:
    root = repo_root()
    errors: list[str] = []

    for path in sorted(root.glob("modules/*.nix")):
        text = uncommented(path)
        spans = linux_spans(text)
        for match in re.finditer(r"\bpkgs\.git(?![\w-])", text):
            if not any(start <= match.start() < end for start, end in spans):
                errors.append(
                    f"{path.relative_to(root)} installs pkgs.git outside the "
                    f"`lib.optionals pkgs.stdenv.isLinux` list. {REASON} "
                    "Move pkgs.git into the Linux-only list."
                )

    macos = root / "hosts" / "macos.nix"
    if macos.is_file():
        text = uncommented(macos)
        if re.search(r"\bpkgs\.git(?![\w-])", text):
            errors.append(f"hosts/macos.nix installs pkgs.git. {REASON} Remove it.")
        if re.search(r"\bbrews\s*=\s*\[[^\]]*\"git\"", text):
            errors.append(
                f'hosts/macos.nix installs git from Homebrew. {REASON} '
                'Remove "git" from homebrew.brews.'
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
