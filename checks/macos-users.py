#!/usr/bin/env python3
"""Both Mac accounts stay declared.

b4240ad, e28f067, and 7e0668b each replaced users.macos with the account of
whichever machine was being edited. The list and the generated configurations
are the rule; this script fails when that rule is undone.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

REQUIRED = ("austinb", "beyaoju")


def repo_root() -> Path:
    if len(sys.argv) > 1:
        return Path(sys.argv[1]).resolve()
    return Path(__file__).resolve().parents[1]


def brace_block(text: str, open_at: int) -> str:
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return text[open_at : index + 1]
    return text[open_at:]


def main() -> None:
    root = repo_root()
    flake_path = root / "flake.nix"
    errors: list[str] = []

    if not flake_path.is_file():
        errors.append(f"Missing {flake_path}. Restore flake.nix.")
        finish(errors)

    flake = flake_path.read_text()
    match = re.search(r"\busers\s*=\s*\{", flake)
    if match is None:
        errors.append(
            "flake.nix has no users = { ... } binding. "
            "Declare users.macos as a list of every Mac account "
            f"({fmt_names(REQUIRED)}) and generate darwinConfigurations with "
            "lib.genAttrs users.macos."
        )
        finish(errors)

    block = brace_block(flake, match.end() - 1)
    string_account = re.search(r"\bmacos\s*=\s*\"([^\"]+)\"\s*;", block)
    list_body = re.search(r"\bmacos\s*=\s*\[(.*?)\]\s*;", block, re.S)

    if string_account and list_body is None:
        errors.append(
            f'users.macos is the single account "{string_account.group(1)}". '
            "Both Mac accounts have to stay declared: b4240ad, e28f067, and "
            "7e0668b each replaced this string with the account of the machine "
            "being edited, which removed the other Mac. "
            f"Set users.macos to a list containing {fmt_names(REQUIRED)}, and "
            "generate darwinConfigurations with lib.genAttrs users.macos. "
            "Do not replace one account with the other."
        )
    elif list_body is None:
        errors.append(
            "users.macos is not a list. "
            f"Set it to a list containing {fmt_names(REQUIRED)} and generate "
            "darwinConfigurations with lib.genAttrs users.macos."
        )
    else:
        declared = re.findall(r'"([^"]+)"', list_body.group(1))
        missing = [name for name in REQUIRED if name not in declared]
        if missing:
            errors.append(
                "users.macos is missing "
                + fmt_names(missing)
                + ". Add the missing account beside the ones already in the "
                "list. Do not replace one Mac account with another "
                "(b4240ad, e28f067, 7e0668b)."
            )

    if re.search(r"genAttrs\s+users\.macos", flake) is None:
        errors.append(
            "darwinConfigurations must be generated with "
            "`lib.genAttrs users.macos`, so every account in the list has a "
            "configuration. Do not assign darwinConfigurations.macos back to "
            "a single darwinSystem."
        )
    if re.search(r"darwinConfigurations\.macos\s*=", flake):
        errors.append(
            "flake.nix assigns darwinConfigurations.macos. That single "
            "configuration is what each machine overwrote. Generate one "
            "configuration per account with lib.genAttrs users.macos instead."
        )

    # README.md documents the accounts. Any other doc may leave them out, but
    # one that names an account names them all.
    for label, required in (("README.md", True), ("AGENTS.md", False)):
        path = root / label
        if not path.is_file():
            if required:
                errors.append(
                    f"Missing {label}. It has to name every Mac account "
                    f"({fmt_names(REQUIRED)}). The README drifted from flake.nix, "
                    "and e28f067 then changed the flake to match the README."
                )
            continue
        text = path.read_text()
        if not required and not any(name in text for name in REQUIRED):
            continue
        for name in REQUIRED:
            if name not in text:
                errors.append(
                    f"{label} does not mention the macOS account {name}. "
                    "Document every account in users.macos. "
                    "e28f067 changed flake.nix to match a README that named "
                    "only one Mac; change an account in the list, and name "
                    "every account in the docs."
                )

    finish(errors)


def fmt_names(names: tuple[str, ...] | list[str]) -> str:
    quoted = [f'"{name}"' for name in names]
    if len(quoted) == 1:
        return quoted[0]
    return ", ".join(quoted[:-1]) + " and " + quoted[-1]


def finish(errors: list[str]) -> None:
    if errors:
        for error in errors:
            print(error, file=sys.stderr)
            print(file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
