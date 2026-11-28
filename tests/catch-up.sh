#!/usr/bin/env bash
# Usage: tests/catch-up.sh   The one-command catch-up of every unit (solutions/NN/catch-up.sh)
# in a throwaway home folder: it makes the unit's folder with the practice start set and
# the course's key pair, keeps a file that is already there, never replaces the key pair,
# and from unit 7 on puts the store's keys in store/.env (copied from an earlier unit's
# folder, or read back from the store's settings). The store's settings are a fake file
# here, read without sudo. Static: no tofu, no libvirt, no store.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# a copy of the repo, so that the key home (labs/01-first-vm/lab_key) is the test's own
git -C "$repo" ls-files -z -c -o --exclude-standard | (cd "$repo" && xargs -0 tar -cf - --) | tar -C "$tmp" -xf -
mkdir -p "$tmp/clone" && mv "$tmp/labs" "$tmp/solutions" "$tmp/tools" "$tmp/clone/"
home=$tmp/home; mkdir -p "$home"
conf=$tmp/lab.conf
run() { HOME=$home CATCHUP_SUDO=env CATCHUP_STORE_CONF=$conf bash "$tmp/clone/solutions/$1/catch-up.sh"; }

work_of() { case $1 in 02-*) echo networks ;; 03-*) echo storage ;; 04-*) echo config-lab ;;
  05-*) echo fleet ;; 06-*) echo mod ;; esac; }
# 01: no key anywhere yet: the key is made in the key home, then copied
out=$(run 01-first-vm) || bad "01: catch-up failed: $out"
[ -f "$tmp/clone/labs/01-first-vm/lab_key" ] && ok "01: key pair made in the key home" ||
  bad "01: no key pair in the key home"
cmp -s "$tmp/clone/labs/01-first-vm/lab_key" "$home/first-vm/lab_key" &&
  ok "01: the same key pair in ~/first-vm" || bad "01: ~/first-vm has another key or none"
for u in 02-networks 03-storage 04-configuration 05-many-machines 06-modules; do
  w=$(work_of "$u"); last=$(ls -d "$tmp/clone/labs/$u/episodes"/ep*/ | tail -n 1)
  mkdir -p "$home/$w"; echo mine > "$home/$w/main.tf"
  out=$(run "$u") || { bad "$u: catch-up failed: $out"; continue; }
  [ "$(cat "$home/$w/main.tf")" = mine ] && ok "$u: a file already there stays" ||
    bad "$u: main.tf was replaced"
  missing=$(cd "$last/start" && find . -type f ! -name main.tf | while read -r f; do
    [ -e "$home/$w/$f" ] || echo "$f"; done)
  [ -z "$missing" ] && ok "$u: every file of $(basename "$last") is there" ||
    bad "$u: missing: $missing"
  cmp -s "$tmp/clone/labs/01-first-vm/lab_key" "$home/$w/lab_key" &&
    ok "$u: the course's key pair" || bad "$u: another key pair or none"
done
# the key pair already in a folder is never replaced
echo other > "$home/mod/lab_key"; run 06-modules > /dev/null
[ "$(cat "$home/mod/lab_key")" = other ] && ok "06: a key pair already there stays" ||
  bad "06: the key pair was replaced"
# 07: no other folder has store keys: read back from the store's settings (fake file)
printf '%s\n' "# The lab's state store, made by store/start.sh." VGW_BACKEND=posix \
  ROOT_ACCESS_KEY_ID=lab-aaaa ROOT_SECRET_ACCESS_KEY=bbbb > "$conf"
out=$(run 07-state) || bad "07: catch-up failed: $out"
grep -qx 'export AWS_ACCESS_KEY_ID=lab-aaaa' "$home/state/store/.env" 2> /dev/null &&
  ok "07: store keys read back from the settings" || bad "07: no store keys in ~/state"
mode=$(stat -c %a "$home/state/store/.env" 2> /dev/null ||
  stat -f %Lp "$home/state/store/.env")
[ "$mode" = 600 ] &&
  ok "07: store/.env is readable by you only" || bad "07: store/.env mode is not 600"
# 08 and 09: copied from the earlier unit's folder, the same keys
for u in 08-golden-images 09-environments; do
  w=golden; [ "$u" = 09-environments ] && w=environments
  out=$(run "$u") || { bad "$u: catch-up failed: $out"; continue; }
  cmp -s "$home/state/store/.env" "$home/$w/store/.env" &&
    ok "$u: the same store keys as unit 7 (one store)" || bad "$u: other store keys"
done
# no unit after 10
HOME=$home bash "$tmp/clone/tools/catch-up.sh" 10-capstone > /dev/null 2>&1 &&
  bad "10: catch-up accepted unit 10" || ok "10: no catch-up after the last unit"
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
