#!/usr/bin/env python3
"""Every GitHub Actions workflow pins its actions, time-boxes its jobs, and
declares its token permissions.

Pinning and time-boxing were added to workflows after the fact in 7593f3d,
a8e291e, and 3ac2dd6, because bcf27bb, 4445d06, 751b199, and 9677383 each
shipped a workflow with floating `uses:` tags and no `timeout-minutes`.
A tag can be moved to different code, a job without a timeout holds a runner
for six hours, and a workflow with no `permissions:` gets the repository
default token.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

PINNED = re.compile(r"@[0-9a-f]{40}\s+#\s*\S+")
USES = re.compile(r"^\s*-?\s*uses:\s*(\S+)(.*)$")
TOP_LEVEL_KEY = re.compile(r"^([A-Za-z_-]+):")
JOB_KEY = re.compile(r"^  ([A-Za-z0-9_-]+):\s*$")


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def jobs(lines: list[str]) -> dict[str, list[str]]:
    found: dict[str, list[str]] = {}
    current: list[str] | None = None
    in_jobs = False
    for line in lines:
        top = TOP_LEVEL_KEY.match(line)
        if top:
            in_jobs = top.group(1) == "jobs"
            current = None
            continue
        job = JOB_KEY.match(line)
        if in_jobs and job:
            current = found.setdefault(job.group(1), [])
        elif in_jobs and current is not None:
            current.append(line)
    return found


def problems(path: Path, name: str) -> list[str]:
    lines = path.read_text().splitlines()
    errors: list[str] = []

    if not any(line.startswith("permissions:") for line in lines):
        errors.append(
            f"{name} has no top-level `permissions:`, so its token gets the "
            "repository default. Add `permissions: {contents: read}` and widen "
            "it only for a job that needs more."
        )

    for number, line in enumerate(lines, start=1):
        match = USES.match(line)
        if not match or match.group(1).startswith("./"):
            continue
        action, rest = match.groups()
        if not PINNED.search(action + rest):
            errors.append(
                f"{name}:{number} uses {action}, which is not pinned to a "
                "commit. Replace the tag with the commit SHA it points to and "
                "keep the tag in a trailing comment: "
                "`uses: owner/repo@<40-hex sha> # v1.2.3`. Dependabot keeps "
                "pinned actions current."
            )

    for job, body in jobs(lines).items():
        if not any(re.match(r"^    timeout-minutes:\s*\d+\s*$", line) for line in body):
            errors.append(
                f"{name} job `{job}` has no `timeout-minutes`. A hung job would "
                "hold its runner for six hours. Add `timeout-minutes: <n>` at "
                "the job level, a little above its normal run time."
            )
    return errors


def main() -> None:
    root = repo_root()
    errors: list[str] = []
    for path in sorted((root / ".github" / "workflows").glob("*.y*ml")):
        errors += problems(path, f".github/workflows/{path.name}")

    if errors:
        for error in errors:
            print(error, file=sys.stderr)
            print(file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
