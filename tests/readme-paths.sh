#!/usr/bin/env bash
# Usage: tests/readme-paths.sh   The first command of every code episode is
# "cp -r $LAB/episodes/..." with LAB set from the README. That path must exist after the
# steps of the root README: it is the folder "git clone" makes. Checks that the root
# README clones into your home folder, that every LAB= and S= path of every README starts
# with ~/infrastructure-as-code-fundamentals-labs (the clone's folder name), that the
# folder behind each path exists in the repo, and that no old folder name is left.
# Static: no tofu, no libvirt.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo" || exit 1
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }
clone=infrastructure-as-code-fundamentals-labs

url=$(sed -n 's|^git clone \(.*\)$|\1|p' README.md | head -n 1)
base=$(basename "${url%.git}")
[ "$base" = "$clone" ] && ok "root README: git clone makes the folder $clone" ||
  bad "root README: git clone makes '$base', not $clone"
grep -q '^cd ~$' README.md && ok "root README: clones from the home folder (cd ~)" ||
  bad "root README: no 'cd ~' before the clone"

old=$(git grep -n 'iac-labs' -- README.md TROUBLESHOOTING.md labs solutions setup || true)
[ -z "$old" ] && ok "no README or script names the old folder iac-labs" ||
  { bad "old folder name iac-labs:"; echo "$old" | sed 's/^/      /'; }

n=0
while IFS= read -r line; do
  f=${line%%:*}; rest=${line#*:}; rest=${rest#*:}
  path=$(sed -n 's|.*~/\([^ `)]*\).*|\1|p' <<< "$rest" | head -n 1)
  [ -n "$path" ] || continue
  n=$((n + 1))
  case $path in
    "$clone"/*) rel=${path#"$clone"/}
      [ -e "$rel" ] && continue
      bad "$f: ~/$path is not a folder of the repo" ;;
    *) bad "$f: ~/$path does not start with ~/$clone/" ;;
  esac
done < <(git grep -n -E '^(LAB|S)=~/|`LAB=~/|patch -p1 < ~/' -- 'labs/*.md' 'solutions/*.md')
[ "$n" -gt 0 ] && ok "$n LAB= or S= paths checked" || bad "no LAB= path found (pattern broken?)"
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
