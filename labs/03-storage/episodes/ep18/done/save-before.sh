#!/usr/bin/env bash
# Usage: ./save-before.sh   The practice (episode 18), before the rebuild: saves in
# before.txt the three facts that check.sh compares after it. Line 1: web-2's domain
# UUID (virsh domuuid). Line 2: the text of /data/proof.txt on web-2. Line 3: the UUID
# of web-1's data filesystem. Write /data/proof.txt on web-2 first. Prints the file.
set -euo pipefail
cd "$(dirname "$0")"                # vm.sh, lab_key, before.txt and the state live here
source ./vm.sh
ip=$(tofu output -raw web_1_ip)
fsuuid=$(vm sudo blkid -s UUID -o value /dev/vdb)
ip=$(tofu output -raw web_2_ip)
proof=$(vm cat /data/proof.txt) ||
  { echo "no /data/proof.txt on web-2 yet: write it first (step 3)" >&2; exit 1; }
{ virsh -c qemu:///system domuuid storage-web-2 | awk 'NF'; echo "$proof"
  echo "$fsuuid"; } > before.txt
cat before.txt
