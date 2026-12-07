#!/usr/bin/env python3
"""Files Nix reads are tracked by git.

Nix evaluates the flake from the files git tracks. An untracked .nix file
fails to import, and an untracked skill directory is silently left unlinked.
Staging is enough; a commit is not needed. Inside the Nix build there is no
.git, and every file is tracked by construction, so the check skips there.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def main() -> None:
    root = repo_root()
    if not (root / ".git").exists():
        return
    untracked = subprocess.run(
        ["git", "-C", str(root), "ls-files", "--others", "--exclude-standard", "--",
         "*.nix", "agents/skills", "checks"],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.split()
    if untracked:
        print(
            "Nix evaluates only files git tracks, so it cannot see "
            + ", ".join(untracked)
            + ". Stage them with git add. A commit is not needed.",
            file=sys.stderr,
        )
        sys.exit(1)


if __name__ == "__main__":
    main()
