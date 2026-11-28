#!/usr/bin/env bash
# Usage: bash ~/iac-labs/solutions/08-golden-images/catch-up.sh
# Makes this unit's folder again as the unit leaves it (its files and your key pair;
# no VM), so that the next unit can carry it forward. Your own files stay.
# What it does, line by line: tools/catch-up.sh at the top of the repo.
exec bash "$(dirname "$0")/../../tools/catch-up.sh" 08-golden-images
