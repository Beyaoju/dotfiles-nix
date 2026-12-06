#!/usr/bin/env python3
"""Ghostty keys that one build rejects stay out of the shared file.

Ghostty treats an unknown key as a hard error and does not start. 18f879a
moved macos-titlebar-style out of the shared file for that reason. The macOS
theme name has to be spelled the way the built-in resource is spelled;
8cbcac6 records that the lowercase form does not resolve.
"""

from __future__ import annotations

import sys
from pathlib import Path

THEME = "Catppuccin Mocha"


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def assignments(path: Path) -> list[tuple[str, str]]:
    found = []
    if not path.is_file():
        return found
    for line in path.read_text().splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or "=" not in stripped:
            continue
        key, value = stripped.split("=", 1)
        value = value.split("#", 1)[0].strip()
        found.append((key.strip(), value))
    return found


def main() -> None:
    root = repo_root()
    shared_path = root / "config" / "ghostty" / "config"
    macos_path = root / "config" / "ghostty" / "macos.conf"
    omarchy_path = root / "config" / "ghostty" / "omarchy.conf"
    errors: list[str] = []

    for path in (shared_path, macos_path, omarchy_path):
        if not path.is_file():
            errors.append(
                f"Missing {path.relative_to(root)}. Ghostty's shared config "
                "includes exactly one platform file; restore the split from 18f879a."
            )
    if errors:
        finish(errors)

    shared = assignments(shared_path)
    macos = assignments(macos_path)
    omarchy = assignments(omarchy_path)

    for key, _value in shared:
        if key.startswith(("macos-", "linux-", "gtk-")):
            platform = "macos.conf" if key.startswith("macos-") else "omarchy.conf"
            errors.append(
                f"config/ghostty/config sets {key}. Ghostty rejects an unknown "
                "key as a hard error and does not start, and this key is not "
                "valid on both builds. 18f879a moved macos-titlebar-style out "
                "of this file for that reason. Move the line to "
                f"config/ghostty/{platform}."
            )

    for key, _value in omarchy:
        if key.startswith("macos-"):
            errors.append(
                f"config/ghostty/omarchy.conf sets {key}. That key is macOS-only "
                "and would stop Ghostty from starting on Linux. Move it to "
                "config/ghostty/macos.conf."
            )

    for key, _value in macos:
        if key.startswith(("linux-", "gtk-")):
            errors.append(
                f"config/ghostty/macos.conf sets {key}. That key is Linux-only. "
                "Move it to config/ghostty/omarchy.conf."
            )

    themes = [value for key, value in macos if key == "theme"]
    if themes != [THEME]:
        shown = themes[0] if themes else "none"
        errors.append(
            "config/ghostty/macos.conf must set `theme = Catppuccin Mocha`. "
            f"It is {shown!r}. The lowercase \"catppuccin-mocha\" spelling "
            "other tools use does not match Ghostty's built-in resource and "
            "does not resolve (8cbcac6)."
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
