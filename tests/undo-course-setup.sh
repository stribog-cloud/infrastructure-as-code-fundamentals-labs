#!/usr/bin/env bash
# Usage: tests/undo-course-setup.sh   Proves that setup/undo-course-setup.sh never runs a
# script it found by searching your home folder, never deletes in a folder it found by
# itself, and runs the clone's own store/remove.sh with only the folders you named.
# A fake clone, a fake home, and a fake sudo: nothing real is touched. No tofu, no libvirt.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d /tmp/undo-test.XXXXXX); trap 'rm -rf "$work"' EXIT
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }

clone=$work/clone; home=$work/home; bin=$work/bin
mkdir -p "$clone/setup" "$clone/labs/10-capstone/store" "$bin" \
  "$home/mine/store" "$home/found/store" "$home/found/packer"
cp "$repo/setup/undo-course-setup.sh" "$clone/setup/"
# the clone's own remove.sh is a stub that records its arguments
cat > "$clone/labs/10-capstone/store/remove.sh" <<'STUB'
#!/usr/bin/env bash
echo "args: $*" >> "$LOG"
STUB
# a script a search would find: it must never run
cat > "$home/found/store/remove.sh" <<'STUB'
#!/usr/bin/env bash
echo "FOUND SCRIPT RAN" >> "$LOG"
STUB
chmod +x "$clone/labs/10-capstone/store/remove.sh" "$home/found/store/remove.sh"
for d in mine found; do
  touch "$home/$d/lab_key" "$home/$d/store/.env"
done
touch "$home/found/packer/build_key"
printf '#!/usr/bin/env bash\necho "sudo $*" >> "$LOG"\n' > "$bin/sudo"; chmod +x "$bin/sudo"
export LOG=$work/log; : > "$LOG"

run() { HOME=$home PATH="$bin:$PATH" bash "$clone/setup/undo-course-setup.sh" "$@" 2>&1; }

# (a) a dry run lists, changes nothing, and does not offer the found folder for deletion
out=$(run --dry-run "$home/mine")
echo "$out" | grep -q "$home/mine/lab_key" && ok "dry run: the named folder's key is listed" ||
  bad "dry run: the named folder's key is not listed"
echo "$out" | sed -n '/remove these secret files/,/It will not touch/p' |
  grep -q "$home/found" && bad "dry run: a found folder is listed for deletion" ||
  ok "dry run: a found folder is not listed for deletion"
echo "$out" | grep -q "you did not name" && echo "$out" | grep -q "$home/found" &&
  ok "dry run: the found folder is only reported" || bad "dry run: the found folder is not reported"
[ -e "$home/mine/lab_key" ] && [ -e "$home/found/lab_key" ] && ok "dry run: nothing deleted" ||
  bad "dry run deleted a file"

# (b) --yes: the clone's remove.sh runs with only the named store folder; found is untouched
: > "$LOG"
run --yes "$home/mine" > "$work/yes.txt"
grep -q "args: $home/mine/store$" "$LOG" && ok "remove.sh got only the named store folder" ||
  bad "remove.sh arguments: $(grep args "$LOG")"
grep -q "FOUND SCRIPT RAN" "$LOG" && bad "a script found by searching was run" ||
  ok "no script found by searching was run"
[ ! -e "$home/mine/lab_key" ] && ok "--yes: the named folder's key is removed" ||
  bad "--yes: the named folder's key is still there"
[ -e "$home/found/lab_key" ] && [ -e "$home/found/store/.env" ] &&
  [ -e "$home/found/packer/build_key" ] && ok "--yes: the found folder is untouched" ||
  bad "--yes: a file in the found folder was deleted"

# (c) --yes with no folder named: remove.sh gets no folder, found stays
: > "$LOG"
run --yes > /dev/null
grep -qx "args: " "$LOG" && ok "no folder named: remove.sh gets no folder" ||
  bad "no folder named: $(grep args "$LOG")"
[ -e "$home/found/lab_key" ] && ok "no folder named: the found folder is untouched" ||
  bad "no folder named: found folder touched"
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
