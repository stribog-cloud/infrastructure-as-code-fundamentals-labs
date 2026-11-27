#!/usr/bin/env bash
# Usage: store/ls.sh   Lists the objects in the state bucket: size in bytes, then the
# key (the object's name). A key may contain slashes, like a path:
# lab/terraform.tfstate. It is one object, not a folder with a file in it.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
xml=$(s3 GET "$BUCKET?list-type=2" -f) ||
  { echo "the store did not answer: is it started? (store/start.sh)" >&2; exit 1; }
# The answer is XML: one <Contents> block for each object, with its <Key> and its
# <Size>.
objects=$(echo "$xml" | sed 's/<Contents>/\n/g' |
  sed -n 's|.*<Key>\([^<]*\)</Key>.*<Size>\([^<]*\)</Size>.*|\2 \1|p')
echo "bucket $BUCKET:"
if [ -n "$objects" ]; then echo "$objects" | awk '{printf "  %8s  %s\n", $1, $2}'
else echo "  (no objects)"; fi
