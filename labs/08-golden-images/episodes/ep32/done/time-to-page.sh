#!/usr/bin/env bash
# Unit 8: how long until the web page answers?
#   ./time-to-page.sh <ip> [text]
# Asks the VM at <ip> for its page twice a second, until the answer contains the text
# (default "Hello"). Start it right after "tofu apply" has finished: the VM is booting,
# and this counts the seconds until it serves the page.
set -euo pipefail
ip=${1:?usage: ./time-to-page.sh <ip> [text]}
want=${2:-Hello}

start=$(date +%s.%N)
# curl fails or answers with something else while the VM boots; keep asking. Give up
# after 5 minutes.
until curl -s --max-time 2 "http://$ip" | grep -q "$want"; do
  too_long=$(awk -v s="$start" -v n="$(date +%s.%N)" 'BEGIN { print (n - s > 300) }')
  [ "$too_long" = 0 ] || { echo "No answer from $ip after 5 minutes" >&2; exit 1; }
  sleep 0.5
done
end=$(date +%s.%N)

# awk does the sum: the shell cannot calculate with decimals.
awk -v s="$start" -v e="$end" -v ip="$ip" \
  'BEGIN { printf "page of %s answered %.1f s after this script started\n", ip, e - s }'
