#!/usr/bin/env bash
# Usage: store/remove.sh [STORE_FOLDER...]   Removes the store for good: the service,
# its settings, the package, the data folder with every state file in it, and the keys
# in store/.env. Only when you are done with the course: it cannot be undone. A
# STORE_FOLDER is a copy of this store/ folder in your own work folder (for example
# ~/capstone/store): its .env is removed too. Only the folders you name are touched.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
echo "This deletes $STORE_DATA (every object in the store), $STORE_CONF,"
echo "the versitygw package and store/.env."
read -r -p "Type yes to delete them: " answer
[ "$answer" = yes ] || { echo "Nothing deleted."; exit 1; }
sudo systemctl disable --now versitygw@"$STORE_NAME" --quiet 2>/dev/null || true
sudo rm -f "$STORE_CONF"
sudo rm -rf "$STORE_DATA"
# purge: the package and its settings
if dpkg -s versitygw > /dev/null 2>&1; then sudo apt-get purge -y versitygw; fi
rm -f "$STORE_ENV"
for d in "$@"; do
  [ -d "$d" ] || { echo "not a folder: $d" >&2; continue; }
  rm -f -- "$d/.env" && echo "removed $d/.env"
done
echo "store removed"
