#!/usr/bin/env bash
# Usage: tests/copies.sh   Every copy of a file that lives in many places (the store
# scripts, each unit's cleanup.sh and its shared part, the workspaces demo cleanup,
# tests/cleanup.sh) matches its one source: tools/copies.py --check. A copy edited by
# hand fails here; edit the source and run python3 tools/copies.py instead.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
python3 "$repo/tools/copies.py" --check
