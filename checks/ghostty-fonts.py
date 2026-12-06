#!/usr/bin/env python3
"""Font packages follow the shared Ghostty font-family.

90f67dd switched the shared font to JetBrains Mono and updated the Mac
package list, then left Fira Code, Maple Mono, and Symbols Nerd Font in the
Linux list. This fails when a font package is not the configured family
(or Hack, which is kept on purpose) or when the Mac does not install the
configured family.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

# Ghostty font-family value -> the nixpkgs attribute that provides it.
FAMILY_PACKAGE = {
    "JetBrainsMono Nerd Font": "jetbrains-mono",
    "Hack Nerd Font Mono": "hack",
    "Fira Code": "fira-code",
    "Maple Mono": "maple-mono",
    "Symbols Nerd Font Mono": "symbols-only",
}

# Hack is the editor font. b8c50cc kept it when the terminal font changed,
# and 90f67dd did not remove it. It is not required to match font-family.
EXTRA_PACKAGES = {"hack"}

PACKAGE_RE = re.compile(
    r"pkgs\.(?:(fira-code)|(maple-mono)(?:\.truetype)?|nerd-fonts\.(hack|symbols-only|jetbrains-mono))"
)


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def assignments(path: Path) -> list[tuple[str, str]]:
    found = []
    for line in path.read_text().splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or "=" not in stripped:
            continue
        key, value = stripped.split("=", 1)
        value = value.split("#", 1)[0].strip()
        found.append((key.strip(), value))
    return found


def packages_in(path: Path) -> set[str]:
    found = set()
    for line in path.read_text().splitlines():
        code = line.split("#", 1)[0]
        for match in PACKAGE_RE.finditer(code):
            found.add(next(group for group in match.groups() if group))
    return found


def main() -> None:
    root = repo_root()
    errors: list[str] = []
    config = root / "config" / "ghostty" / "config"
    macos = root / "hosts" / "macos.nix"
    home = root / "modules" / "home.nix"
    for path in (config, macos, home):
        if not path.is_file():
            errors.append(f"Missing {path}. Restore it before checking font packages.")
    if errors:
        finish(errors)

    families = [value for key, value in assignments(config) if key == "font-family"]
    if len(families) != 1:
        errors.append(
            "config/ghostty/config must set exactly one font-family. "
            "That line is the source of truth for the font packages on both hosts. "
            f"Found: {families or 'none'}."
        )
        finish(errors)

    family = families[0]
    package = FAMILY_PACKAGE.get(family)
    if package is None:
        known = ", ".join(sorted(FAMILY_PACKAGE))
        errors.append(
            f'config/ghostty/config sets font-family to "{family}", which has no '
            "package mapping in checks/ghostty-fonts.py. Add the mapping, install "
            "that package in hosts/macos.nix fonts.packages, and remove the "
            "previous terminal font from hosts/macos.nix and from the Linux list "
            f"in modules/home.nix. Known families: {known}."
        )
        finish(errors)

    allowed = {package} | EXTRA_PACKAGES
    darwin_packages = packages_in(macos)
    linux_packages = packages_in(home)

    if package not in darwin_packages:
        errors.append(
            f'hosts/macos.nix fonts.packages is missing {package}, which provides '
            f'font-family "{family}". Add it there (pkgs.nerd-fonts.{package} '
            "when it is a nerd font, otherwise pkgs."
            f"{package}). Omarchy supplies this family from its own packages, "
            "so modules/home.nix does not need a copy."
        )

    extras = []
    for label, found in (("hosts/macos.nix", darwin_packages), ("modules/home.nix", linux_packages)):
        for name in sorted(found - allowed):
            extras.append(f"  {label}: {name}")
    if extras:
        errors.append(
            f'config/ghostty/config sets font-family to "{family}" '
            f"(package {package}). These font packages do not provide it, so "
            "Ghostty never uses them. 90f67dd removed the old fonts from the "
            "Mac list and left the Linux copies in modules/home.nix:\n"
            + "\n".join(extras)
            + "\nRemove each package from the file listed above. Hack "
            "(pkgs.nerd-fonts.hack) may "
            "stay; it is the editor font, not the terminal font. When you "
            "change font-family, update hosts/macos.nix in the same change "
            "and delete the previous family from both package lists."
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
