#!/usr/bin/env bash
# Usage: tests/practice-run.sh rebuild|destroy-all|reboot-only
# Does what a learner does for the practice task, once the files are changed (the
# solution, or a wrong solution): apply; write the proof file on web-2 and save
# before.txt; rebuild web-2 the given way; grow web-2's data disk to 2 GiB. Used by
# tests/check-negative.sh. It changes VMs and writes before.txt in the lab folder.
set -uo pipefail
cd "$(dirname "$0")/.."
mode=${1:?usage: practice-run.sh rebuild|destroy-all|reboot-only}
source ./vm.sh
v="virsh -c qemu:///system"
log() { echo "-- $*"; }
apply() { tofu apply -auto-approve -input=false -no-color "$@" 2>&1 | tail -n 2; }
wait_vm() { # wait_vm <ip>: ssh answers and cloud-init is done
  ip=$1
  for _ in $(seq 60); do vm true 2> /dev/null && break; sleep 3; done
  vm cloud-init status --wait > /dev/null 2>&1
}

log "first build of web-2 with its data disk"
# web-2 needs a fresh OS disk so that its cloud-init formats the new disk.
apply -replace=libvirt_volume.web_2_disk -replace=libvirt_domain.web_2
ip1=$(tofu output -raw web_1_ip); ip2=$(tofu output -raw web_2_ip)
wait_vm "$ip1"; wait_vm "$ip2"
ip=$ip1; fsuuid=$(vm sudo blkid -s UUID -o value /dev/vdb)
ip=$ip2
text="proof written before the rebuild"
vm "echo '$text' | sudo tee /data/proof.txt; sync" > /dev/null
./save-before.sh                    # the learner's step 3: before.txt, three lines
[ "$(sed -n 3p before.txt)" = "$fsuuid" ] || { echo "save-before.sh: wrong line 3" >&2; exit 1; }

log "rebuild web-2: $mode"
case "$mode" in
  rebuild) apply -replace=libvirt_volume.web_2_disk -replace=libvirt_domain.web_2 ;;
  destroy-all) tofu destroy -auto-approve -input=false -no-color 2>&1 | tail -n 1
    apply ;;
  reboot-only) $v reboot storage-web-2; sleep 20 ;;
  *) echo "unknown mode $mode" >&2; exit 2 ;;
esac
ip1=$(tofu output -raw web_1_ip); ip2=$(tofu output -raw web_2_ip)
wait_vm "$ip1"; wait_vm "$ip2"

log "grow web-2's data disk to 2 GiB"
$v blockresize storage-web-2 vdb 2G
ip=$ip2; vm sudo resize2fs /dev/vdb 2>&1 | tail -n 1
