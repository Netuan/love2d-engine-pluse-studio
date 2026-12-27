#!/usr/bin/env python3
"""Zero-dependency Lua 5.1 / LuaJIT syntax & basic static linter for Pluse Studio."""
from __future__ import annotations

import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCAN_DIRS = [ROOT / "native" / "template", ROOT / "tests", ROOT / "tools"]
TODO_RE = re.compile(r"\b(TODO|FIXME|HACK|XXX)\b")
TRAILING_WS_RE = re.compile(r"[ \t]+$")


def find_lua_compiler() -> list[str]:
    if shutil.which("luajit"):
        return ["luajit", "-bl"]
    if shutil.which("luac"):
        return ["luac", "-p"]
    if shutil.which("lua"):
        # Fallback: parse via loadfile without executing
        return ["lua", "-e", "local f,e=loadfile(arg[1]); if not f then io.stderr:write(e..'\\n'); os.exit(1) end"]
    raise RuntimeError("No Lua compiler/runtime found (expected luajit, luac, or lua).")


def check_syntax(compiler: list[str], path: Path) -> tuple[bool, str]:
    cmd = compiler + [str(path)]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        msg = (proc.stderr or proc.stdout).strip()
        return False, msg
    return True, ""


def check_style(path: Path) -> list[str]:
    warnings: list[str] = []
    text = path.read_text(encoding="utf-8")
    rel = path.relative_to(ROOT)
    for idx, line in enumerate(text.splitlines(), start=1):
        if "\t" in line:
            warnings.append(f"WARN {rel}:{idx}: tab character found (use 2 spaces)")
        if TRAILING_WS_RE.search(line):
            warnings.append(f"WARN {rel}:{idx}: trailing whitespace")
        if TODO_RE.search(line) and "TODO_RE" not in line:
            warnings.append(f"WARN {rel}:{idx}: unresolved marker ({line.strip()})")
        if len(line) > 120:
            warnings.append(f"WARN {rel}:{idx}: line exceeds 120 chars ({len(line)})")
    return warnings


def main() -> int:
    compiler = find_lua_compiler()
    files: list[Path] = []
    for base in SCAN_DIRS:
        if base.exists():
            files.extend(sorted(base.rglob("*.lua")))

    if not files:
        print("No Lua files found.")
        return 1

    print(f"Lua lint engine: {' '.join(compiler[:2])}")
    errors = 0
    warnings = 0

    for path in files:
        rel = path.relative_to(ROOT)
        ok, err = check_syntax(compiler, path)
        if not ok:
            print(f"FAIL {rel}: {err}")
            errors += 1
        else:
            print(f"PASS {rel}")
        for w in check_style(path):
            print(f"  {w}")
            warnings += 1

    print(f"\nSummary: {len(files)} file(s), {errors} error(s), {warnings} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
