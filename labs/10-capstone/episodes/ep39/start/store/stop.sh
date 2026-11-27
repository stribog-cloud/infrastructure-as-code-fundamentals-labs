#!/usr/bin/env bash
# Usage: store/stop.sh   Stops the store, and stops it from starting at boot. The data
# stays in its folder and the keys in store/.env: store/start.sh starts it again with
# everything as it was (later units use it again).
set -euo pipefail
source "$(dirname "$0")/lib.sh"
sudo systemctl disable --now versitygw@"$STORE_NAME" --quiet
echo "service: versitygw@$STORE_NAME is" \
  "$(systemctl is-active versitygw@"$STORE_NAME" || true); data kept in $STORE_DATA"
