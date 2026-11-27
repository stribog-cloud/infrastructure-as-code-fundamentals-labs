#!/usr/bin/env bash
# Usage: tests/cleanup.sh   Proves that cleanup.sh deletes only what this unit created,
# by exact name, and shows the list before it asks. No tofu, no libvirt: a fake virsh,
# tofu and sudo work on a folder of files. The same file is in every unit.
#   (a) with the unit's own objects AND look-alike objects of other people (a VM, disk,
#       network and pool whose names start the same way, or with dev-, config-, state-),
#       answering "yes" removes the unit's objects and leaves every look-alike;
#   (b) it prints the list before it asks, and answering "no" deletes nothing;
#   (c) a pool with this unit's name whose folder is not its own folder is not this
#       unit's: the pool and its folder stay; sudo only ever removes exact paths;
#   (d) a second run finds nothing to delete;
#   (e) --yes with objects the OpenTofu state does not know stops and deletes nothing;
#       --yes when the state knows every name removes them; --list deletes nothing;
#   (f) a file in the folder of the unit's own pool that is not on its list (the pool's
#       folder goes with rm -rf) is in the list as "other", and --yes stops on it.
set -o pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d /tmp/cleanup-test.XXXXXX); trap 'rm -rf "$work"' EXIT
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }

# The exact names the script declares, between its two marker lines.
declared=$(sed -n '/^# The exact objects/,/^present()/p' "$unit/cleanup.sh")
[ -n "$declared" ] || { echo "FAIL  no 'The exact objects' block in cleanup.sh"; exit 1; }
eval "$(echo "$declared" | sed '$d')"   # sets domains volumes networks pools files

fake=$work/fake      # the fake libvirt: one file for every object
bin=$work/bin
images=/var/lib/libvirt/images
mkdir -p "$bin" "$work/unit"
cat > "$bin/virsh" <<'EOF'
#!/usr/bin/env bash
# fake virsh: virsh -c URI COMMAND ARGS; objects are files under $FAKE
shift 2
cmd=$1; shift
pool=""; args=()
while [ $# -gt 0 ]; do
  case $1 in --pool) pool=$2; shift 2 ;; --*) shift ;; *) args+=("$1"); shift ;; esac
done
a=${args[0]:-}
log() { echo "$cmd $*" >> "$FAKE/mutations.log"; }
case $cmd in
  list) ls "$FAKE/domain" 2> /dev/null ;;
  net-list) ls "$FAKE/network" 2> /dev/null ;;
  pool-list) ls "$FAKE/pool" 2> /dev/null ;;
  vol-list) printf ' Name   Path\n--------------\n'; ls "$FAKE/volume/$a" 2> /dev/null ;;
  dominfo) [ -e "$FAKE/domain/$a" ] ;;
  net-info) [ -e "$FAKE/network/$a" ] ;;
  pool-info) [ -e "$FAKE/pool/$a" ] ;;
  vol-info) [ -e "$FAKE/volume/$pool/$a" ] ;;
  pool-dumpxml) echo "<pool><target><path>$(cat "$FAKE/pool/$a")</path></target></pool>" ;;
  undefine) log "$a"; rm -f "$FAKE/domain/$a" ;;
  vol-delete) log "$pool/$a"; rm -f "$FAKE/volume/$pool/$a" ;;
  net-undefine) log "$a"; rm -f "$FAKE/network/$a" ;;
  pool-undefine) log "$a"; rm -f "$FAKE/pool/$a" ;;
  destroy|net-destroy|pool-destroy) log "$a" ;;
  pool-refresh) ;;
  *) echo "fake virsh: unexpected command $cmd" >&2; exit 1 ;;
esac
EOF
cat > "$bin/tofu" <<'EOF'
#!/usr/bin/env bash
# fake tofu: "show -json" prints a "name" for every line of $FAKE/known
echo "tofu $*" >> "$FAKE/tofu.log"
case "$*" in
  "workspace list") echo "* default" ;;
  "show -json") [ -f "$FAKE/known" ] && sed 's/.*/{"name":"&"}/' "$FAKE/known" ;;
esac
exit 0
EOF
cat > "$bin/sudo" <<'EOF'
#!/usr/bin/env bash
# fake sudo: test -e, rm -f, rm -rf and find work on $FAKE/images instead of the host
echo "sudo $*" >> "$FAKE/sudo.log"
args=()
for x in "$@"; do args+=("${x/#\/var\/lib\/libvirt\/images/$FAKE/images}"); done
exec "${args[@]}"
EOF
chmod +x "$bin"/*

# build_fake MODE: MODE=own puts the unit's own pool folders in place, MODE=elsewhere
# gives the unit's pools a folder that is not their own
build_fake() {
  rm -rf "$fake"; mkdir -p "$fake"/{domain,network,pool,volume,images}
  : > "$fake/mutations.log"; : > "$fake/sudo.log"; : > "$fake/tofu.log"
  rm -f "$fake/known"
  local d pv n p f
  for d in "${domains[@]}"; do touch "$fake/domain/$d"; done
  for n in "${networks[@]}"; do touch "$fake/network/$n"; done
  for p in "${pools[@]}"; do
    mkdir -p "$fake/volume/$p"
    if [ "$1" = own ]; then echo "$images/$p" > "$fake/pool/$p"
      mkdir -p "$fake/images/$p"; else echo "/srv/not-ours/$p" > "$fake/pool/$p"; fi
  done
  mkdir -p "$fake/volume/default"
  for pv in "${volumes[@]}"; do mkdir -p "$fake/volume/${pv%%/*}"; touch "$fake/volume/$pv"; done
  for f in "${files[@]}"; do touch "$fake/images/$f"; done
  # look-alikes that are not this unit's: same prefixes, other names
  for b in dev-db config-other state-x networks-x cap-x mod-x fleet-x golden-x storage-x \
    first-vm-x prod-x itest-x ws-other web-1; do
    touch "$fake/domain/$b" "$fake/network/$b-net" "$fake/volume/default/$b-disk.qcow2"
  done
  for p in "${pools[@]}" ; do touch "$fake/volume/$p/${p}-mine.qcow2"; done
  touch "$fake/volume/default/ubuntu-26.04-cloudimg-20261108.img"
  for b in dev-pool config-datastore storage-datastore; do
    echo "/srv/$b" > "$fake/pool/$b"; mkdir -p "$fake/volume/$b"
  done
  touch "$fake/images/golden-ubuntu-26.04-v9.qcow2" "$fake/images/mine.qcow2"
}
run() {   # run ARGS..., with the answers in $ANSWER; the unit copied to a work folder
  rm -rf "$work/unit"; mkdir -p "$work/unit"
  cp -R "$unit"/. "$work/unit"/
  # STATE=1: a state file in the first state folder, so that cleanup.sh asks tofu
  [ -z "${STATE:-}" ] || : > "$work/unit/${state_dirs[0]}/terraform.tfstate"
  ( cd "$work/unit" && PATH="$bin:$PATH" FAKE="$fake" \
    bash ./cleanup.sh "$@" <<< "${ANSWER:-}" ) > "$work/out.txt" 2>&1
  return $?
}
objects_left() {  # the unit's own objects that still exist in the fake
  local n=0 d pv p
  for d in "${domains[@]}"; do [ -e "$fake/domain/$d" ] && n=$((n + 1)); done
  for pv in "${volumes[@]}"; do [ -e "$fake/volume/$pv" ] && n=$((n + 1)); done
  for d in "${networks[@]}"; do [ -e "$fake/network/$d" ] && n=$((n + 1)); done
  for p in "${pools[@]}"; do [ -e "$fake/pool/$p" ] && n=$((n + 1)); done
  for d in "${files[@]}"; do [ -e "$fake/images/$d" ] && n=$((n + 1)); done
  echo "$n"
}
bystanders_left() {   # 0 when every look-alike is still there
  local missing=0 b p
  for b in dev-db config-other state-x networks-x cap-x mod-x fleet-x golden-x storage-x \
    first-vm-x prod-x itest-x ws-other web-1; do
    [ -e "$fake/domain/$b" ] && [ -e "$fake/network/$b-net" ] &&
      [ -e "$fake/volume/default/$b-disk.qcow2" ] || { echo "gone: $b"; missing=1; }
  done
  for p in dev-pool config-datastore storage-datastore; do
    [ -e "$fake/pool/$p" ] || { echo "gone: pool $p"; missing=1; }
  done
  [ -e "$fake/volume/default/ubuntu-26.04-cloudimg-20261108.img" ] ||
    { echo "gone: the base image"; missing=1; }
  [ -e "$fake/images/mine.qcow2" ] && [ -e "$fake/images/golden-ubuntu-26.04-v9.qcow2" ] ||
    { echo "gone: an image file that is not this unit's"; missing=1; }
  return $missing
}
declared_count=$((${#domains[@]} + ${#volumes[@]} + ${#networks[@]} + ${#pools[@]} + ${#files[@]}))

# (a) answering yes removes exactly the unit's objects
build_fake own
ANSWER="yes" run; rc=$?
if [ "$rc" -eq 0 ]; then ok "cleanup.sh, yes: exit 0 ($declared_count objects)"; else
  bad "cleanup.sh, yes: exited $rc"; sed 's/^/      /' "$work/out.txt" | tail -n 15; fi
left=$(objects_left)
if [ "$left" = 0 ]; then ok "every object of this unit is gone"; else
  bad "$left object(s) of this unit are still there"; fi
if lost=$(bystanders_left); then ok "look-alike VMs, disks, networks and pools are untouched"; else
  bad "a look-alike was removed: $lost"; fi
# sudo may remove only exact paths of this unit
exact_path() {   # is $1 an exact file or pool folder of this unit?
  local base=${1#"$images"/} f
  [ "$base" != "$1" ] || return 1
  for f in "${files[@]}" "${pools[@]}"; do [ "$base" = "$f" ] && return 0; done
  return 1
}
badsudo=""
for path in $(grep -E '^sudo (rm|find)' "$fake/sudo.log" | awk '{print $NF}'); do
  exact_path "$path" || badsudo="$badsudo $path"
done
if [ -z "$badsudo" ]; then ok "sudo removed only exact files and folders of this unit"; else
  bad "sudo removed something else: $badsudo"; fi
grep -q 'rm -rf -- /var/lib/libvirt/images/\*' "$fake/sudo.log" &&
  bad "sudo rm -rf with a glob"
# (d) a second run has nothing to do
ANSWER="" run --yes; rc=$?
if [ "$rc" -eq 0 ] && grep -q 'no libvirt object or image file' "$work/out.txt"; then
  ok "a second run finds nothing to delete"; else bad "second run: exit $rc"; fi

# (b) the list comes before the question; "no" deletes nothing
build_fake own
ANSWER="no" run; rc=$?
shown=$(awk '/what this will delete/ {p=1} p' "$work/out.txt" | head -n $((declared_count + 6)))
first=${domains[0]}; [ -n "$first" ] || first=${networks[0]}
if echo "$shown" | grep -qF "$first" && ! echo "$shown" | grep -qE 'dev-db|config-other|state-x'; then
  ok "the list shows this unit's objects (and no look-alike) before the question"; else
  bad "the list before the question is wrong"; fi
if [ "$rc" -ne 0 ] && [ "$(objects_left)" = "$declared_count" ]; then
  ok "answering no deletes nothing"; else bad "answering no still deleted something"; fi

# (c) a pool with the unit's name and a folder that is not its own: not the unit's
if [ "${#pools[@]}" -gt 0 ]; then
  build_fake elsewhere
  ANSWER="yes" run; rc=$?
  if ! grep -q 'rm -rf' "$fake/sudo.log"; then
    ok "a pool whose folder is not its own: the folder is not removed"; else
    bad "sudo rm -rf ran for a pool folder that is not the unit's own"; fi
  gone=""
  for p in "${pools[@]}"; do
    [ -e "$fake/pool/$p" ] || gone="$gone $p"
    grep -qx "pool-undefine $p" "$fake/mutations.log" && gone="$gone $p(undefined)"
  done
  if [ -z "$gone" ]; then ok "that pool is not destroyed or undefined"; else
    bad "a pool that is not the unit's was touched:$gone"; fi
  grep -q 'left alone' "$work/out.txt" && ok "the script says it left the pool alone" ||
    bad "no 'left alone' message"
  [ "$rc" -eq 0 ] && ok "and it counts as clean (exit 0)" || bad "exit $rc"
fi

# (e) --yes: only what the state knows
build_fake own
ANSWER="" run --yes; rc=$?
if [ "$rc" -ne 0 ] && [ "$(objects_left)" = "$declared_count" ] &&
  grep -q 'nothing' "$work/out.txt" && grep -q 'not in this lab' "$work/out.txt"; then
  ok "--yes with objects the state does not know: stops, deletes nothing"; else
  bad "--yes with unknown objects: exit $rc, $(objects_left) of $declared_count left"; fi
[ -s "$fake/mutations.log" ] && bad "--yes refused, but virsh changed something"
build_fake own
for d in "${domains[@]}" "${networks[@]}" "${pools[@]}"; do echo "$d"; done > "$fake/known"
for pv in "${volumes[@]}"; do echo "${pv#*/}"; done >> "$fake/known"
for p in "${pools[@]}"; do rm -f "$fake/volume/$p/${p}-mine.qcow2"; done
STATE=1 ANSWER="" run --yes; rc=$?
if [ "$rc" -eq 0 ] && [ "$(objects_left)" = 0 ] && bystanders_left > /dev/null; then
  ok "--yes when the state knows every name: all removed, look-alikes kept"; else
  bad "--yes with a known state: exit $rc, $(objects_left) left"
  sed 's/^/      /' "$work/out.txt" | tail -n 15; fi
build_fake own
ANSWER="" run --list; rc=$?
if [ "$rc" -eq 0 ] && [ "$(objects_left)" = "$declared_count" ] &&
  [ ! -s "$fake/tofu.log" ] && [ ! -s "$fake/sudo.log" ]; then
  ok "--list: prints the list, deletes nothing, runs no tofu and no sudo"; else
  bad "--list: exit $rc, $(objects_left) of $declared_count left, or it ran tofu or sudo"; fi
# (f) a file in the own pool's folder that is not on the list: shown, and --yes stops
if [ "${#pools[@]}" -gt 0 ]; then
  build_fake own
  ANSWER="" run --list
  p=${pools[0]}
  if grep -qE "^ *other +$p/$p-mine.qcow2" "$work/out.txt" &&
    grep -qE "^ *folder +$images/$p " "$work/out.txt"; then
    ok "the list names the pool's folder (rm -rf) and the other file in it"; else
    bad "the list does not name the pool's folder or the other file in it"; fi
  for d in "${domains[@]}" "${networks[@]}" "${pools[@]}"; do echo "$d"; done > "$fake/known"
  for pv in "${volumes[@]}"; do echo "${pv#*/}"; done >> "$fake/known"
  STATE=1 ANSWER="" run --yes; rc=$?
  if [ "$rc" -ne 0 ] && [ "$(objects_left)" = "$declared_count" ] &&
    [ -e "$fake/volume/$p/$p-mine.qcow2" ] && [ ! -s "$fake/mutations.log" ]; then
    ok "--yes with another file in the pool's folder: stops, deletes nothing"; else
    bad "--yes with another file in the pool's folder: exit $rc, $(objects_left) left"; fi
fi
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
