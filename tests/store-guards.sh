#!/usr/bin/env bash
# Usage: tests/store-guards.sh   Proves that the store scripts change nothing that is not
# the store's own: store/start.sh stops (before it installs anything) on a /srv/s3 with
# files in it or a lab.conf that it did not make; store/remove.sh deletes the settings
# and the data folder only when the settings carry the mark of start.sh. No root, no
# versitygw: a fake sudo maps /srv/s3 and /etc/versitygw.d into a temporary folder, and
# fake systemctl, dpkg and apt-get only log. Run for the store of unit 7 and unit 10.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d /tmp/store-guards.XXXXXX); trap 'rm -rf "$work"' EXIT
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }
bin=$work/bin; mkdir -p "$bin"
cat > "$bin/sudo" <<'EOF'
#!/usr/bin/env bash
args=()
for x in "$@"; do
  x=${x/#\/srv\/s3/$FAKE/srv/s3}; x=${x/#\/etc\/versitygw.d/$FAKE/etc/versitygw.d}
  args+=("$x")
done
echo "sudo ${args[*]}" >> "$FAKE/log"
exec "${args[@]}"
EOF
for c in systemctl apt-get curl versitygw; do
  printf '#!/usr/bin/env bash\necho "%s $*" >> "$FAKE/log"\n' "$c" > "$bin/$c"
done
printf '#!/usr/bin/env bash\nexit 1\n' > "$bin/dpkg"
chmod +x "$bin"/*

for unit in 07-state 10-capstone; do
  store=$repo/labs/$unit/store
  fresh() {   # fresh: an empty fake machine and a copy of the store folder
    rm -rf "$work/m" "$work/store"; mkdir -p "$work/m/etc/versitygw.d"
    : > "$work/m/log"; cp -R "$store" "$work/store"
  }
  st() { PATH="$bin:$PATH" FAKE=$work/m bash "$work/store/$1" "${@:2}" \
    > "$work/out.txt" 2>&1 <<< "${ANSWER:-}"; }
  mark=$(sed -n 's/^CONF_MARK="\(.*\)"$/\1/p' "$store/lib.sh")
  [ -n "$mark" ] || { bad "$unit: no CONF_MARK in store/lib.sh"; continue; }

  # start.sh: a /srv/s3 with a file of someone else's in it
  fresh; mkdir -p "$work/m/srv/s3"; echo mine > "$work/m/srv/s3/mine.txt"
  st start.sh; rc=$?
  if [ "$rc" -ne 0 ] && ! grep -qE '^(apt-get|curl|systemctl)' "$work/m/log" &&
    [ -e "$work/m/srv/s3/mine.txt" ] && grep -q 'left alone' "$work/out.txt"; then
    ok "$unit start.sh: a foreign, non-empty /srv/s3 stops it before anything"; else
    bad "$unit start.sh with a foreign /srv/s3: exit $rc"; fi
  # start.sh: a lab.conf it did not make
  fresh; echo "VGW_BACKEND=posix" > "$work/m/etc/versitygw.d/lab.conf"
  st start.sh; rc=$?
  if [ "$rc" -ne 0 ] && grep -qx 'VGW_BACKEND=posix' "$work/m/etc/versitygw.d/lab.conf" &&
    ! grep -qE '^(apt-get|curl|systemctl)' "$work/m/log"; then
    ok "$unit start.sh: a lab.conf it did not make stops it, the file is unchanged"; else
    bad "$unit start.sh with a foreign lab.conf: exit $rc"; fi
  # remove.sh: a foreign lab.conf: nothing deleted
  fresh; echo "VGW_BACKEND=posix" > "$work/m/etc/versitygw.d/lab.conf"
  mkdir -p "$work/m/srv/s3/tfstate"
  ANSWER=yes st remove.sh; rc=$?
  if [ "$rc" -ne 0 ] && [ -e "$work/m/etc/versitygw.d/lab.conf" ] && [ -d "$work/m/srv/s3" ]
  then ok "$unit remove.sh: a foreign lab.conf: nothing deleted"; else
    bad "$unit remove.sh with a foreign lab.conf: exit $rc"; fi
  # remove.sh: no settings, a /srv/s3 of someone else's: kept
  fresh; mkdir -p "$work/m/srv/s3"; echo mine > "$work/m/srv/s3/mine.txt"
  ANSWER=yes st remove.sh; rc=$?
  if [ "$rc" -eq 0 ] && [ -e "$work/m/srv/s3/mine.txt" ] && grep -q 'is kept' "$work/out.txt"
  then ok "$unit remove.sh: a /srv/s3 that no store settings name is kept"; else
    bad "$unit remove.sh with a foreign /srv/s3: exit $rc"; fi
  # remove.sh: the store's own settings and data: both removed
  fresh; mkdir -p "$work/m/srv/s3/tfstate"
  printf '%s\nVGW_BACKEND=posix\nVGW_BACKEND_ARG=/srv/s3\n' "$mark" \
    > "$work/m/etc/versitygw.d/lab.conf"
  ANSWER=yes st remove.sh; rc=$?
  if [ "$rc" -eq 0 ] && [ ! -e "$work/m/etc/versitygw.d/lab.conf" ] && [ ! -e "$work/m/srv/s3" ]
  then ok "$unit remove.sh: the store's own settings and data folder are removed"; else
    bad "$unit remove.sh with the store's own files: exit $rc"; fi
  # remove.sh: answering no deletes nothing
  fresh; mkdir -p "$work/m/srv/s3/tfstate"
  printf '%s\nVGW_BACKEND_ARG=/srv/s3\n' "$mark" > "$work/m/etc/versitygw.d/lab.conf"
  ANSWER=no st remove.sh; rc=$?
  if [ "$rc" -ne 0 ] && [ -e "$work/m/etc/versitygw.d/lab.conf" ] && [ -d "$work/m/srv/s3" ]
  then ok "$unit remove.sh: answering no deletes nothing"; else
    bad "$unit remove.sh, no: exit $rc"; fi
done
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
