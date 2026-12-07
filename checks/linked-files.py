#!/usr/bin/env python3
"""Only authored files are linked for tools that write beside their config.

Herdr keeps logs, sockets, sessions, and plugins under ~/.config/herdr, and
Rex writes ssh_config and terminfo-hosts beside init.lua. A whole-directory
link would put that runtime state in this repository.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

STATEFUL = ("herdr", "rex")


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def main() -> None:
    root = repo_root()
    errors: list[str] = []
    tools = "|".join(STATEFUL)
    directory_link = re.compile(
        rf'"(?:\.config/|\$\{{dotfiles\}}/config/)({tools})/?"'
        rf'|xdg\.configFile\.?"?({tools})"?\s*[.=]'
    )

    for path in sorted(root.glob("modules/*.nix")) + sorted(root.glob("hosts/*.nix")):
        text = re.sub(r"#.*", "", path.read_text())
        for match in directory_link.finditer(text):
            tool = match.group(1) or match.group(2)
            errors.append(
                f"{path.relative_to(root)} links the whole {tool} config "
                f"directory. {tool} writes runtime state there, which would land "
                f"in this repository. Link each authored file on its own, as "
                f'".config/{tool}/<file>".source = mkOutOfStoreSymlink '
                f'"${{dotfiles}}/config/{tool}/<file>".'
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
