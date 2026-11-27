#!/usr/bin/env bash
# Usage: tests/shortcuts.sh   Every place in this lab that holds a shortcut which is fine
# for a throwaway lab and wrong for real servers must carry a comment that starts with
# "LAB SHORTCUT:" within two lines of it. This greps for the patterns and fails if a tag
# is missing (lines of one group, such as a comment and the options it explains, cover
# each other). Read-only, needs only python3.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
python3 -I - "$unit" <<'PY'
import pathlib, re, sys

unit = pathlib.Path(sys.argv[1])
# (file name pattern, line pattern, what it is)
RULES = [
    (r"cloud-init.*\.ya?ml$|seed-user-data\.pkrtpl$", r"NOPASSWD", "passwordless sudo"),
    (r"(^|/)vm\.sh$", r"StrictHostKeyChecking=no|UserKnownHostsFile=/dev/null",
     "host-key checking off"),
    (r"inventory\.tftpl$", r"host_key_checking|UserKnownHostsFile", "host-key checking off"),
    (r"README\.md$", r"ssh-keygen\b.*-N ''", "a key without a passphrase"),
    (r"store/lib\.sh$", r"http://", "the store on plain http"),
    (r"envs/(dev|prod)/backend\.tf$", r"endpoints\s*=",
     "dev and prod share a host, a store and keys"),
]
bad = 0
for path in sorted(unit.rglob("*")):
    if not path.is_file() or ".terraform" in path.parts or path.name.startswith("lab_key"):
        continue
    rel = str(path.relative_to(unit))
    try:
        lines = path.read_text().splitlines()
    except UnicodeDecodeError:
        continue
    for fpat, lpat, what in RULES:
        if not re.search(fpat, rel):
            continue
        last = -99      # the last covered match: lines of one group cover each other
        for i, line in enumerate(lines):
            if "LAB SHORTCUT:" in line or not re.search(lpat, line):
                continue
            near = lines[max(0, i - 2):i + 3]
            if any("LAB SHORTCUT:" in n for n in near) or i - last <= 2:
                last = i
            else:
                print(f"FAIL  {rel}:{i + 1}: {what}: no LAB SHORTCUT: tag within two lines")
                bad = 1
print("RESULT: FAIL" if bad else "RESULT: PASS")
sys.exit(bad)
PY
