#!/usr/bin/env bash
# Usage: tests/fill.sh episodes/epNN [TARGET_DIR]
# Types the answers of one episode into the gaps of its skeleton files, in place, the way
# a learner does: for every file episodes/epNN/answers/<file>.fill, the files <file> in
# TARGET_DIR (default: the lab folder) have their marker lines "# TYPE HERE (n): ..."
# (or "<!-- TYPE HERE (n): ... -->") and the hint lines under them ("# shape: ...",
# "# names: ...", "# values: ...", "# text: ...", "# hint: ...") replaced by the n-th
# block of the answers. In a
# .fill file the blocks are separated by a line holding only "@@". This is for the
# lab's own tests (tests/skeleton.sh); a learner types the lines by hand. The answers
# folder is episodes/epNN/answers unless the environment variable ANSWERS_DIR names one.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
ep=${1:?usage: tests/fill.sh episodes/epNN [TARGET_DIR]}
ep=$(cd "$ep" 2>/dev/null && pwd) || ep=$(cd "$here/$1" && pwd)
target=${2:-$here}
python3 -I - "$ep" "$target" "${ANSWERS_DIR:-$ep/answers}" <<'PY'
import pathlib, re, sys

ep, target, answers = map(pathlib.Path, sys.argv[1:4])
marker = re.compile(r"^[ \t]*(#|<!--)[ \t]*TYPE HERE \((\d+)\):")
hint = re.compile(r"^[ \t]*(#|<!--|//)[ \t]*(shape|names|values|text|hint):")
bad = 0
for fill in sorted(answers.rglob("*.fill")):
    rel = fill.relative_to(answers).with_suffix("")
    chunks, cur = [], []
    for line in fill.read_text().splitlines():
        if line == "@@":
            chunks.append(cur)
            cur = []
        else:
            cur.append(line)
    chunks.append(cur)
    path = target / rel
    out, n, inhint = [], 0, False
    for line in path.read_text().splitlines():
        m = marker.match(line)
        if inhint and hint.match(line):
            continue  # the hint lines under a marker go with it
        inhint = bool(m)
        if not m:
            out.append(line)
            continue
        n += 1
        if int(m.group(2)) != n or n > len(chunks):
            print(f"{rel}: marker ({m.group(2)}) is out of order or has no answer", file=sys.stderr)
            bad = 1
            break
        out.extend(chunks[n - 1])
    else:
        if n != len(chunks):
            print(f"{rel}: {n} markers but {len(chunks)} answer blocks", file=sys.stderr)
            bad = 1
        else:
            path.write_text("\n".join(out) + "\n")
sys.exit(bad)
PY
