#!/usr/bin/env bash
# Usage: store/cat.sh KEY   Prints one object from the state bucket, for example the
# lock while a run holds it:
#   store/cat.sh lab/terraform.tfstate.tflock
set -euo pipefail
source "$(dirname "$0")/lib.sh"
s3 GET "$BUCKET/${1:?usage: store/cat.sh KEY}" -f ||
  { echo "no object $1 in bucket $BUCKET" >&2; exit 1; }
echo
