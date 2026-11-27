#!/usr/bin/env bash
# Usage: tests/readme-paths.sh   The first command of every code episode is
# "cp -r $LAB/episodes/..." with LAB set from the README. That path must exist after the
# steps of the root README: it is the folder "git clone" makes. Checks that the root
# README clones into ~/iac-labs, that every LAB= and S= path of every README starts with
# ~/iac-labs (the course's clone folder, decision D25), that the folder behind each path
# exists in the repo, and that no README tells you another folder name.
# Static: no tofu, no libvirt.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo" || exit 1
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }
clone=iac-labs

# the root README clones into ~/iac-labs, on one logical line (a backslash may continue it)
flat=$(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' README.md)
echo "$flat" | grep -qE '^git clone +[^ ]+ +~/iac-labs$' &&
  ok "root README: git clone ... ~/iac-labs" || bad "root README: no 'git clone <url> ~/iac-labs'"
echo "$flat" | grep -q '^cd ~/iac-labs$' && ok "root README: then cd ~/iac-labs" ||
  bad "root README: no 'cd ~/iac-labs' after the clone"
long=$(git grep -n 'infrastructure-as-code-fundamentals-labs' -- 'labs/*.md' 'solutions/*.md' | grep -v 'github.com' || true)
[ -z "$long" ] && ok "no README tells you to use another folder name for the clone" ||
  { bad "another clone folder name:"; echo "$long" | sed 's/^/      /'; }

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

# every code episode has a marker line "# Episode NN" or "## Episode NN" in its unit README
# (the plan's budget script counts the commands of an episode between two markers)
missing=""
for e in $(seq 5 47); do
  nn=$(printf '%02d' "$e")
  grep -qE "^#+ ?([0-9]+\. )?Episode $nn" labs/*/README.md || missing="$missing $nn"
done
[ -z "$missing" ] && ok "every episode from 05 to 47 has a marker in a unit README" ||
  bad "no '# Episode NN' marker for:$missing"
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
