#!/usr/bin/env bash
# Usage: store/remove.sh   Removes the store for good: the service, its settings, the
# package, the data folder with every state file in it, and the keys in store/.env. Only
# when you are done with the course: it cannot be undone.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
echo "This deletes $STORE_DATA (every object in the store), $STORE_CONF,"
echo "the versitygw package, store/.env and the passphrase backup."
read -r -p "Type yes to delete them: " answer
[ "$answer" = yes ] || { echo "Nothing deleted."; exit 1; }
sudo systemctl disable --now versitygw@"$STORE_NAME" --quiet 2>/dev/null || true
sudo rm -f "$STORE_CONF"
sudo rm -rf "$STORE_DATA"
# purge: the package and its settings
if dpkg -s versitygw > /dev/null 2>&1; then sudo apt-get purge -y versitygw; fi
rm -f "$STORE_ENV" "$STORE_DIR/passphrase.backup"
echo "store removed"
