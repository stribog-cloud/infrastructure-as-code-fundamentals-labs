#!/usr/bin/env python3
"""Usage: python3 tools/copies.py [--check]   Writes every copy of the files that exist in
many places of this repo from one source each. --check changes nothing: it lists every
copy that differs from its source and exits 1 if any does (tests/copies.sh runs it).

Maintainer tool: a learner never runs it. Edit the source, then run this, never a copy.

  tools/store/*.sh           -> every store/ folder (units 7 to 10, their episode sets,
                                solutions). Lines between "# @if passphrase" and
                                "# @else" or "# @end" are kept only in unit 7 (the
                                encrypted state, episode 31); lines between "# @else"
                                and "# @end" only in the other units.
  tools/cleanup-shared.sh    -> the part of every labs/NN/cleanup.sh from "present() {"
                                to its end line: the same in every unit.
  labs/NN/cleanup.sh         -> labs/NN/episodes/*/*/cleanup.sh, labs/NN/before/,
                                solutions/NN/*/ (each unit's own list of names).
  labs/09-*/workspaces-demo/cleanup.sh -> the same file in unit 9's episode sets.
  tools/tests-cleanup.sh     -> labs/*/tests/cleanup.sh
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / "tools"
SHARED_START = "present() {"
SHARED_END = "# (end of the part that is the same in every unit's cleanup.sh)"


def render(text, features):
    """Keep the lines of the @if blocks whose feature is on (and @else when it is off)."""
    out, stack = [], []   # stack of "is this block kept"
    for line in text.splitlines(keepends=True):
        s = line.strip()
        m = re.fullmatch(r"# @if (\w+)", s)
        if m:
            stack.append(m.group(1) in features)
            continue
        if s == "# @else":
            if not stack:
                raise ValueError("@else without @if")
            stack[-1] = not stack[-1]
            continue
        if s == "# @end":
            if not stack:
                raise ValueError("@end without @if")
            stack.pop()
            continue
        if all(stack):
            out.append(line)
    if stack:
        raise ValueError("@if without @end")
    return "".join(out)


def with_shared(text, shared, where):
    lines = text.splitlines(keepends=True)
    try:
        a = next(i for i, l in enumerate(lines) if l.startswith(SHARED_START))
        b = next(i for i, l in enumerate(lines) if l.rstrip("\n") == SHARED_END)
    except StopIteration:
        raise SystemExit(f"{where}: no '{SHARED_START}' line or no end line")
    return "".join(lines[:a]) + shared + "".join(lines[b + 1:])


def units():
    return sorted(p for p in (ROOT / "labs").iterdir() if re.match(r"\d\d-", p.name))


def plan():
    """Yield (target path, wanted text, mode) for every generated file."""
    store = sorted((TOOLS / "store").glob("*.sh"))
    store_dirs = sorted(
        d for d in list(ROOT.glob("labs/*/store")) + list(ROOT.glob("labs/*/episodes/*/*/store"))
        + list(ROOT.glob("solutions/*/*/store")) if d.is_dir())
    for d in store_dirs:
        rel = d.relative_to(ROOT).parts
        feats = {"passphrase"} if rel[1].startswith("07-") else set()
        for src in store:
            yield d / src.name, render(src.read_text(), feats), src.stat().st_mode
    shared = (TOOLS / "cleanup-shared.sh").read_text()
    for u in units():
        src = u / "cleanup.sh"
        if not src.exists():
            continue
        text = with_shared(src.read_text(), shared, src.relative_to(ROOT))
        mode = src.stat().st_mode
        yield src, text, mode
        sol = ROOT / "solutions" / u.name
        copies = list(u.glob("episodes/*/*/cleanup.sh")) + list(u.glob("before/cleanup.sh")) \
            + list(sol.glob("*/cleanup.sh"))
        for c in sorted(copies):
            yield c, text, mode
        ws = u / "workspaces-demo" / "cleanup.sh"
        if ws.exists():
            for c in sorted(u.glob("episodes/*/*/workspaces-demo/cleanup.sh")):
                yield c, ws.read_text(), ws.stat().st_mode
    t = TOOLS / "tests-cleanup.sh"
    for u in units():
        if (u / "tests").is_dir():
            yield u / "tests" / "cleanup.sh", t.read_text(), t.stat().st_mode


def main(argv):
    check = "--check" in argv
    bad = 0
    targets = list(plan())
    # a unit's cleanup.sh is a target (its shared part) and a source (its copies): write
    # the sources first, then plan again so the copies get the new text
    if not check:
        for path, text, mode in targets:
            if path.name == "cleanup.sh" and path.parent.parent.name == "labs":
                if not path.exists() or path.read_text() != text:
                    path.write_text(text)
        targets = list(plan())
    for path, text, mode in targets:
        rel = path.relative_to(ROOT)
        if path.exists() and path.read_text() == text and (path.stat().st_mode & 0o111) == (
                mode & 0o111):
            continue
        if check:
            print(f"DIFFERS  {rel}")
            bad += 1
        else:
            path.write_text(text)
            path.chmod(mode & 0o777)
            print(f"wrote    {rel}")
    if check:
        print(f"RESULT: {'PASS' if bad == 0 else 'FAIL'} ({len(targets)} copies, {bad} differ)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
