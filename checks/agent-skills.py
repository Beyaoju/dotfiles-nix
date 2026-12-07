#!/usr/bin/env python3
"""agents/skills holds only skills authored here.

Tools install and update their own skills (plannotator, visual-explainer,
rex from `rex skill setup`, twg). A copy here would shadow the tool's version
on every host and stop updating.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

TOOL_MANAGED = re.compile(r"^(plannotator.*|visual-explainer|rex|twg.*)$")


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def main() -> None:
    root = repo_root()
    skills = root / "agents" / "skills"
    errors = [
        f"agents/skills/{path.name} is a tool-managed skill. Its own tool installs "
        "and updates it, and a copy here would shadow that version on every "
        "host. Delete the directory and leave the skill local and untracked."
        for path in sorted(skills.iterdir() if skills.is_dir() else [])
        if path.is_dir() and TOOL_MANAGED.match(path.name)
    ]

    if errors:
        for error in errors:
            print(error, file=sys.stderr)
            print(file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
