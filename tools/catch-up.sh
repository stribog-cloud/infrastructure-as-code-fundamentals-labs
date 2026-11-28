#!/usr/bin/env bash
# Usage: bash ~/iac-labs/solutions/NN-name/catch-up.sh
# (each unit's solution folder has a catch-up.sh that runs this file for its unit)
#
# Lost the work folder of a unit, or starting the course at a later unit? This makes
# the folder again as the unit leaves it, so that the next unit can carry it forward:
#   - the files of the unit's last episode (its practice start set: everything the
#     earlier episodes built), added only where that file is missing: yours stay;
#   - your key pair: the one key pair of the course, made in episode 03 in
#     ~/iac-labs/labs/01-first-vm (made there now if it is missing);
#   - from unit 7 on, the store's keys in store/.env: the one store of the course
#     (copied from another unit's folder, or read back from the store's settings, or,
#     if the store was never set up, set up now by store/start.sh and stopped again).
# It builds no VM: every unit ends with its machines destroyed, and the next unit
# builds its own from code. It never deletes anything.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
unit=${1:?usage: tools/catch-up.sh NN-name (or run solutions/NN-name/catch-up.sh)}
case $unit in
  01-first-vm)      work=first-vm     last=ep11 ;;
  02-networks)      work=networks     last=ep14 ;;
  03-storage)       work=storage      last=ep18 ;;
  04-configuration) work=config-lab   last=ep22 ;;
  05-many-machines) work=fleet        last=ep26 ;;
  06-modules)       work=mod          last=ep30 ;;
  07-state)         work=state        last=ep34 ;;
  08-golden-images) work=golden       last=ep38 ;;
  09-environments)  work=environments last=ep44 ;;
  *) echo "catch-up: no unit $unit (nothing comes after unit 10)" >&2; exit 2 ;;
esac
dest=$HOME/$work
start=$repo/labs/$unit/episodes/$last/start
key_home=$repo/labs/01-first-vm
[ -d "$start" ] || { echo "catch-up: no $start: is this the clone?" >&2; exit 1; }

# 1. The files, without replacing any file that is already there.
mkdir -p "$dest"
added=0
while IFS= read -r -d '' f; do
  rel=${f#"$start"/}
  [ -e "$dest/$rel" ] && continue
  mkdir -p "$(dirname "$dest/$rel")"
  cp -p "$f" "$dest/$rel"
  added=$((added + 1))
done < <(find "$start" -type f -print0)
echo "files: $added added to ~/$work from the $last start set (yours stay)"

# 2. The key pair of the course.
if [ ! -f "$key_home/lab_key" ]; then
  # LAB SHORTCUT: -N '' gives the throwaway key no passphrase, as in episode 03.
  ssh-keygen -q -t ed25519 -N '' -f "$key_home/lab_key"
  echo "key pair: made in ~/iac-labs/labs/01-first-vm (it was missing)"
fi
if [ -f "$dest/lab_key" ]; then
  echo "key pair: already in ~/$work"
else
  cp "$key_home/lab_key" "$key_home/lab_key.pub" "$dest/"
  echo "key pair: copied into ~/$work from ~/iac-labs/labs/01-first-vm"
fi

# 3. The store's keys (units 7 to 9).
if [ -d "$dest/store" ] && [ ! -f "$dest/store/.env" ]; then
  sudo_cmd=${CATCHUP_SUDO-sudo}
  conf=${CATCHUP_STORE_CONF:-/etc/versitygw.d/lab.conf}
  mark="# The lab's state store, made by store/start.sh."
  found=""
  for w in environments golden state; do
    [ -f "$HOME/$w/store/.env" ] && { found=$HOME/$w/store/.env; break; }
  done
  if [ -n "$found" ]; then
    (umask 077; cp "$found" "$dest/store/.env")
    echo "store keys: copied from ${found/#$HOME/~} (one store, one set of keys)"
  elif $sudo_cmd test -f "$conf" &&
    [ "$($sudo_cmd head -n 1 "$conf")" = "$mark" ]; then
    echo "store keys: read back from the store's settings ($conf, with sudo)"
    id=$($sudo_cmd sed -n 's/^ROOT_ACCESS_KEY_ID=//p' "$conf")
    secret=$($sudo_cmd sed -n 's/^ROOT_SECRET_ACCESS_KEY=//p' "$conf")
    (
      umask 077
      {
        echo "# Keys for the lab's state store, read back by catch-up.sh."
        echo "# Do not share, do not commit, do not show."
        echo "# Load them into a terminal with:  source store/.env"
        echo "export AWS_ACCESS_KEY_ID=$id"
        echo "export AWS_SECRET_ACCESS_KEY=$secret"
      } > "$dest/store/.env"
    )
  else
    echo "store: not set up here yet: store/start.sh sets it up (sudo)"
    (cd "$dest" && store/start.sh && store/stop.sh)
  fi
fi

echo "~/$work is ready; no VM was built: the next unit builds its own from code"
