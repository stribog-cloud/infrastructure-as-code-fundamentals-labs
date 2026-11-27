#!/usr/bin/env bash
# Usage: store/remove.sh [STORE_FOLDER...]   Removes the store for good: the service,
# its settings, the package, the data folder with every state file in it, and the keys
# in store/.env. Only when you are done with the course: it cannot be undone. A
# STORE_FOLDER is a copy of this store/ folder in your own work folder (for example
# ~/capstone/store): its .env is removed too. Only the folders you name are touched.
# The settings file and the data folder are removed only if store/start.sh made them
# (the mark on the first line of the settings): a /srv/s3 of your own is left alone. An
# empty settings file (left by a start.sh stopped half way) is removed too.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
if sudo test -e "$STORE_CONF" && ! ours && ! empty_conf; then
  echo "$STORE_CONF was not made by store/start.sh: it is left alone, and" >&2
  echo "nothing was deleted." >&2
  exit 1
fi
data=no
if ours && sudo grep -qx "VGW_BACKEND_ARG=$STORE_DATA" "$STORE_CONF"; then data=yes; fi
if [ "$data" = yes ]; then
  echo "This deletes $STORE_DATA (every object in the store), $STORE_CONF,"
elif sudo test -d "$STORE_DATA" && [ -z "$(sudo ls -A "$STORE_DATA")" ]; then
  data=empty   # made by a start.sh stopped before its settings: it holds nothing
  echo "This deletes the empty folder $STORE_DATA, $STORE_CONF if it is there,"
elif sudo test -e "$STORE_DATA"; then
  echo "$STORE_DATA is kept: no settings of this store name it (delete it by hand"
  echo "only if you know it holds nothing of yours)."
  echo "This deletes $STORE_CONF if it is there,"
else
  echo "This deletes $STORE_CONF if it is there,"
fi
# @if passphrase
echo "the versitygw package, store/.env and the passphrase backup."
# @else
echo "the versitygw package and store/.env."
# @end
read -r -p "Type yes to delete them: " answer
[ "$answer" = yes ] || { echo "Nothing deleted."; exit 1; }
sudo systemctl disable --now versitygw@"$STORE_NAME" --quiet 2>/dev/null || true
if ours || empty_conf; then sudo rm -f "$STORE_CONF"; fi
# a temporary settings file of a start.sh that was stopped before its last step
if ours "$STORE_CONF.new"; then sudo rm -f "$STORE_CONF.new"; fi
if [ "$data" = yes ]; then sudo rm -rf "$STORE_DATA"; fi
if [ "$data" = empty ]; then sudo rmdir "$STORE_DATA"; fi
# purge: the package and its settings
if dpkg -s versitygw > /dev/null 2>&1; then sudo apt-get purge -y versitygw; fi
# @if passphrase
rm -f "$STORE_ENV" "$STORE_DIR/passphrase.backup"
# @else
rm -f "$STORE_ENV"
# @end
for d in "$@"; do
  [ -d "$d" ] || { echo "not a folder: $d" >&2; continue; }
# @if passphrase
  rm -f -- "$d/.env" "$d/passphrase.backup" && echo "removed $d/.env"
# @else
  rm -f -- "$d/.env" && echo "removed $d/.env"
# @end
done
echo "store removed"
