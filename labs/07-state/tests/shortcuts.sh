#!/usr/bin/env bash
# Usage: tests/shortcuts.sh   Every place in this lab that holds a shortcut which is fine
# for a throwaway lab and wrong for real servers must carry a comment that starts with
# "LAB SHORTCUT:" within two lines of it. This greps for the patterns and fails if a tag
# is missing (a tag above in the same block, with no blank line between, also covers it:
# a comment and the options it explains). Read-only, needs only python3.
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
    (r"encryption\.tf(\.example)?$", r'key_provider "pbkdf2"', "the passphrase kept in a file"),
    (r"store/start\.sh$", r"export TF_VAR_state_passphrase", "the passphrase kept in a file"),
    (r"envs/(dev|prod)/backend\.tf$", r"endpoints\s*=",
     "dev and prod share a host, a store and keys"),
    (r"ubuntu\.pkr\.hcl$", r"^\s*shutdown_command\s*=", "the temporary sudo of the build user"),
    (r"store/lib\.sh$", r"http://", "the store on plain http"),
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
        for i, line in enumerate(lines):
            if "LAB SHORTCUT:" in line or not re.search(lpat, line):
                continue
            # covered: a tag within two lines, or above it in the same block (no blank line
            # in between, at most 12 lines up): a comment and the options it explains.
            ok = any("LAB SHORTCUT:" in n for n in lines[max(0, i - 2):i + 3])
            for j in range(i - 1, max(-1, i - 13), -1):
                if not lines[j].strip():
                    break
                if "LAB SHORTCUT:" in lines[j]:
                    ok = True
                    break
            if not ok:
                print(f"FAIL  {rel}:{i + 1}: {what}: no LAB SHORTCUT: tag within two lines")
                bad = 1
print("RESULT: FAIL" if bad else "RESULT: PASS")
sys.exit(bad)
PY
