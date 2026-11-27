#!/usr/bin/env bash
# Usage: ./check.sh [--hint N]   The unit 3 practice check. Run it in your lab folder
# after the task. Read-only: it creates and changes nothing. One line PASS or FAIL per
# check, a "hint:" line under every FAIL (what was tested and where to look, never the
# answer), then RESULT. ./check.sh --hint 1 (or 2, 3) prints a hint of the ladder: open
# the next one only after you have tried for a while. The practice task: web-2 gets its
# own data disk, is rebuilt without losing the file on it, and the disk is grown.
# before.txt (your lab folder) holds three lines saved before the rebuild: web-2's
# domain UUID, the proof text on web-2's /data, and web-1's data filesystem UUID.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, before.txt and the state live here
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip

hints=(
  "The check wants a second data disk on web-2, proof that its file survived a
rebuild, and a grown disk."
  "Copy the first data volume and disk entry for web-2 and set its flag to true; save
the domain UUID and the proof text in before.txt before the rebuild; rebuild only the
VM and its OS disk."
  "-replace=libvirt_volume.web_2_disk -replace=libvirt_domain.web_2; run sync after
writing the file; then blockresize to 2G and resize2fs."
)
if [ "${1:-}" = "--hint" ]; then
  n="${2:-}"
  case "$n" in
    1 | 2 | 3) h=${hints[$((n - 1))]}
      echo "hint $n: ${h//$'\n'/ }" | fold -s -w 80 | sed 's/ *$//'
      exit 0 ;;
  esac
  echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2
fi

fail=0
check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" > /dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}
v="virsh -c qemu:///system"
ip1=$(tofu output -raw web_1_ip 2> /dev/null) || ip1=""
ip2=$(tofu output -raw web_2_ip 2> /dev/null) || ip2=""
# line N of before.txt, blank lines left out (virsh domuuid prints one after the UUID)
line() { awk 'NF' before.txt 2> /dev/null | sed -n "${1}p"; }

both_volumes() {
  $v vol-info storage-web-1-data.qcow2 --pool storage-data &&
    $v vol-info storage-web-2-data.qcow2 --pool storage-data
}
both_running() {
  $v domstate storage-web-1 | grep -q running &&
    $v domstate storage-web-2 | grep -q running
}
before_saved() { [ "$(awk 'NF' before.txt 2> /dev/null | wc -l)" -ge 3 ]; }
mounted_2() { ip=$ip2; [ "$(vm findmnt -n -o SOURCE /data)" = /dev/vdb ]; }
proof_same() {
  ip=$ip2; [ -n "$(line 2)" ] && [ "$(vm sudo cat /data/proof.txt)" = "$(line 2)" ]
}
proof_older() {
  ip=$ip2
  local boot mtime
  boot=$(vm 'date -d "$(uptime -s)" +%s') || return 1
  mtime=$(vm sudo stat -c %Y /data/proof.txt) || return 1
  [ "$mtime" -lt "$boot" ]
}
rebuilt() { [ -n "$(line 1)" ] && [ "$($v domuuid storage-web-2)" != "$(line 1)" ]; }
two_gib() {
  ip=$ip2
  [ "$(vm lsblk -bdn -o SIZE /dev/vdb)" = 2147483648 ] &&
    [ "$(vm df -B1 --output=size /data | tail -n 1 | tr -d ' ')" -gt 1800000000 ]
}
web1_untouched() {
  ip=$ip1
  [ -n "$(line 3)" ] && [ "$(vm sudo blkid -s UUID -o value /dev/vdb)" = "$(line 3)" ]
}
no_changes() {
  tofu plan -detailed-exitcode -lock=false -input=false -no-color
  [ $? -eq 0 ]
}

check "pool storage-data is active" \
  "virsh -c qemu:///system pool-info storage-data; tofu apply creates the pool" \
  bash -c "$v pool-info storage-data | grep -q '^State: *running'"
check "both data volumes are in the pool" \
  "virsh -c qemu:///system vol-list storage-data: web-1's volume and web-2's" \
  both_volumes
check "storage-web-1 and storage-web-2 are running" \
  "virsh -c qemu:///system list --all shows both VMs" \
  both_running
check "before.txt holds the three saved lines" \
  "before.txt here: web-2's domain UUID, the proof text, web-1's disk UUID" \
  before_saved
check "web-2: the data disk is mounted at /data" \
  "web-2 needs its own data disk in storage.tf and main.tf, formatted by cloud-init" \
  mounted_2
check "web-2: the proof text survived the rebuild" \
  "/data/proof.txt on web-2 must equal line 2 of before.txt" \
  proof_same
check "web-2: the proof file is older than the VM's boot" \
  "the file was written before the rebuild: stat on it against uptime -s on web-2" \
  proof_older
check "web-2 was rebuilt: its domain UUID changed" \
  "virsh domuuid storage-web-2 against line 1 of before.txt; a reboot keeps it" \
  rebuilt
check "web-2: /data is 2 GiB" \
  "lsblk and df on web-2: the disk and the filesystem on it both grew" \
  two_gib
check "web-1: the data disk is untouched" \
  "blkid on web-1's /dev/vdb against line 3 of before.txt" \
  web1_untouched
check "tofu plan finds nothing to change" \
  "tofu plan: the files and the real VMs must agree; did you run tofu apply?" \
  no_changes

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
