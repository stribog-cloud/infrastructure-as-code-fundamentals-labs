#!/usr/bin/env bash
# Usage: tests/gitignore-keys.sh   The lab's ssh key pair (made in episode 03 with
# ssh-keygen -f lab_key, copied into the work folder in episode 07) must never be
# committed. Asks git (git check-ignore -v) about both files in the first lab's folder
# and in a work folder inside the repo, and prints the rule that matches.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo" || exit 1
fail=0
for d in labs/01-first-vm labs/01-first-vm/work-folder; do
  for f in lab_key lab_key.pub; do
    if out=$(git check-ignore -v "$d/$f"); then echo "PASS  $out"
    else echo "FAIL  $d/$f is not ignored"; fail=1; fi
  done
done
[ "$fail" -eq 0 ] && echo "RESULT: PASS" || { echo "RESULT: FAIL"; exit 1; }
