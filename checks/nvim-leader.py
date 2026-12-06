#!/usr/bin/env python3
"""Leader maps must not make Neovim wait timeoutlen.

In a terminal the leader is a typed space, so a terminal-mode <leader>
mapping waits timeoutlen before the space reaches the shell. c8a5d80 removed
<leader>tm from terminal mode after 05367ab added it. A shorter map that is
a prefix of a longer one in the same mode waits the same way; 05367ab moved
<leader>t to <leader>tt so it would not prefix the test maps.
"""

from __future__ import annotations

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
        cut = None
        index = 0
        while index < len(line):
            char = line[index]
            if quote:
                if char == quote:
                    quote = None
                index += 1
                continue
            if char in ("'", '"'):
                quote = char
                index += 1
                continue
            if line.startswith("--", index):
                cut = index
                break
            index += 1
        if cut is None:
            kept.append(line)
        else:
            newline = "\n" if line.endswith("\n") else ""
            kept.append(line[:cut] + newline)
    return "".join(kept)


def parse_modes(expr: str, default: list[str]) -> list[str]:
    expr = expr.strip()
    if expr.startswith("{") and expr.endswith("}"):
        return re.findall(r"""['"]([^'"]+)['"]""", expr)
    if len(expr) >= 2 and expr[0] == expr[-1] and expr[0] in ("'", '"'):
        return [expr[1:-1]]
    return default


def unquote(expr: str) -> str:
    expr = expr.strip()
    if len(expr) >= 2 and expr[0] == expr[-1] and expr[0] in ("'", '"'):
        return expr[1:-1]
    return expr


def matching_brace(text: str, open_at: int) -> int:
    depth = 0
    quote = None
    index = open_at
    while index < len(text):
        char = text[index]
        if quote:
            if char == quote:
                quote = None
            index += 1
            continue
        if char in ("'", '"'):
            quote = char
            index += 1
            continue
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return index
        index += 1
    return len(text) - 1


def keymap_set_calls(text: str, path: Path, found: list[tuple[str, str, str]]) -> None:
    pattern = re.compile(
        r"vim\.keymap\.set\(\s*"
        r"((?:\{[^}]*\})|'(?:\\'|[^'])*'|\"(?:\\\"|[^\"])*\")\s*,\s*"
        r"('(?:\\'|[^'])*'|\"(?:\\\"|[^\"])*\")"
    )
    for match in pattern.finditer(text):
        modes = parse_modes(match.group(1), ["n"])
        lhs = unquote(match.group(2))
        for mode in modes:
            found.append((mode, lhs, str(path)))


def keys_tables(text: str) -> list[str]:
    tables = []
    for match in re.finditer(r"\bkeys\s*=\s*\{", text):
        open_at = match.end() - 1
        close_at = matching_brace(text, open_at)
        tables.append(text[open_at : close_at + 1])
    return tables


def lazy_entries(text: str, path: Path, found: list[tuple[str, str, str]]) -> None:
    for table in keys_tables(text):
        for match in re.finditer(r"\{\s*('(?:\\'|[^'])*'|\"(?:\\\"|[^\"])*\")", table):
            # '<leader>' .. i is one key per index, not a mapping of <leader> itself.
            after = table[match.end() : match.end() + 8]
            if after.lstrip().startswith(".."):
                continue
            open_at = match.start()
            close_at = matching_brace(table, open_at)
            body = table[open_at : close_at + 1]
            if re.search(r"\bgroup\s*=", body):
                continue
            lhs = unquote(match.group(1))
            if not re.search(r"\bdesc\s*=|\bfunction\s*\(", body):
                continue
            mode_match = re.search(
                r"\bmode\s*=\s*(\{[^}]*\}|'(?:\\'|[^'])*'|\"(?:\\\"|[^\"])*\")",
                body,
            )
            modes = parse_modes(mode_match.group(1), ["n"]) if mode_match else ["n"]
            for mode in modes:
                found.append((mode, lhs, str(path)))


def main() -> None:
    root = repo_root()
    lua_root = root / "config" / "nvim"
    if not lua_root.is_dir():
        print(f"Missing {lua_root}. Restore config/nvim.", file=sys.stderr)
        sys.exit(1)

    found: list[tuple[str, str, str]] = []
    for path in sorted(lua_root.rglob("*.lua")):
        text = strip_lua_comments(path.read_text())
        keymap_set_calls(text, path, found)
        lazy_entries(text, path, found)

    errors: list[str] = []
    seen: dict[tuple[str, str], str] = {}
    for mode, lhs, path in found:
        key = (mode, lhs)
        if key in seen and seen[key] != path:
            errors.append(
                f"{lhs} in mode {mode} is mapped in both {rel(root, seen[key])} "
                f"and {rel(root, path)}. Remove one of them."
            )
        elif key in seen:
            errors.append(
                f"{lhs} in mode {mode} is mapped twice in {rel(root, path)}. "
                "Remove one of them."
            )
        else:
            seen[key] = path
        if mode == "t" and "<leader>" in lhs.lower():
            errors.append(
                f"{rel(root, path)} maps {lhs} in terminal mode. In a terminal "
                "the leader is a typed space, so Neovim waits timeoutlen before "
                "the space reaches the shell, and the rest of the typed word is "
                "replayed as normal-mode keys. c8a5d80 hit this with <leader>tm. "
                "Map it in normal mode only; <C-/> still toggles the terminal "
                "from inside it."
            )

    by_mode: dict[str, list[tuple[str, str]]] = {}
    for (mode, lhs), path in seen.items():
        by_mode.setdefault(mode, []).append((lhs, path))
    for mode, maps in by_mode.items():
        for lhs, path in maps:
            for other, other_path in maps:
                if lhs != other and other.startswith(lhs):
                    errors.append(
                        f"{rel(root, path)} maps {lhs} in mode {mode}, which is a "
                        f"prefix of {other} in {rel(root, other_path)}. Neovim waits "
                        "timeoutlen after the shorter map. 05367ab moved <leader>t "
                        "to <leader>tt so it would not prefix <leader>tf and "
                        "<leader>tn. Give the two maps distinct keys, or remove "
                        "the shorter one."
                    )

    if errors:
        for error in errors:
            print(error, file=sys.stderr)
            print(file=sys.stderr)
        sys.exit(1)


def rel(root: Path, path: str) -> str:
    try:
        return str(Path(path).resolve().relative_to(root))
    except ValueError:
        return path


if __name__ == "__main__":
    main()
