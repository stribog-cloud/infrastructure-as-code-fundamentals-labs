#!/usr/bin/env bash
# Usage: ./check.sh   The unit 8 practice check. Run it in this folder after the practice task is done.
# Read-only: it creates and changes nothing (it reads the template, the image files, libvirt, the state and a plan,
# and asks the VMs). Prints PASS or FAIL for each check, then RESULT.
# The practice task: build version 2 of the golden image with one extra package, tree, next to nginx (add it to the
# apt-get install line in packer/ubuntu.pkr.hcl, then packer build -var version=2 .), copy it to the images folder
# with sudo install -m 0644, point base_image (variables.tf) at it, apply, and run the playbook again.
# Version 1 stays as it is: a new image gets a new number, an old one is never overwritten.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, store/ and .terraform live in this folder
source ./vm.sh              # defines vm(): ssh to a VM, by name
[ -f store/.env ] && source store/.env    # the store's keys, for tofu (never printed)
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "$out" | head -n 3 | sed 's/^/      /'; fail=1; fi
}

images=/var/lib/libvirt/images
v1=$images/golden-ubuntu-26.04-v1.qcow2
v2=$images/golden-ubuntu-26.04-v2.qcow2
extra=tree
prefix=$(tofu output -raw network_name 2>/dev/null); prefix=${prefix%-net}    # golden-net: the prefix is golden

template_has_extra() { grep -E 'apt-get install' packer/ubuntu.pkr.hcl | grep -qw "$extra"; }
# Validate with a version that has no output folder yet: packer refuses a version whose output-N folder exists.
template_valid() { (cd packer && packer validate -var version=check .); }
v2_there() { qemu-img info -U "$v2" | grep -q 'file format: qcow2' && ! qemu-img info -U "$v2" | grep -q 'backing file'; }
# Only the mode: while a VM runs on the image, libvirt makes its own QEMU user the image's owner.
v2_readable() { [ "$(stat -c '%a' "$v2")" = 644 ]; }
v1_kept() { [ -s "$v1" ] && [ "$v1" -ot "$v2" ] && ! cmp -s "$v1" "$v2"; }   # still there, older, and a different file
base_is_v2() { sed -n '/^variable "base_image"/,/^}/p' variables.tf | grep -qE "default += \"$v2\""; }
names=$(tofu output -json web_ips 2>/dev/null | jq -r 'keys[]')
disks_on_v2() {
  local n b
  [ -n "$names" ] || return 1
  for n in $names; do
    b=$(virsh -c qemu:///system vol-dumpxml "$prefix-$n-disk.qcow2" --pool default | sed -n '/<backingStore>/,/<\/backingStore>/s|.*<path>\(.*\)</path>.*|\1|p')
    [ "$b" = "$v2" ] || { echo "$n: $b"; return 1; }
  done
}
wait_ssh() { local n; for n in $names; do for _ in $(seq 48); do vm "$n" true 2>/dev/null && break; sleep 5; done; done; }
on_every_vm() { local n; for n in $names; do vm "$n" "$1" > /dev/null || { echo "$n: no"; return 1; }; done; }
pages() { local n ip; for n in $names; do ip=$(tofu output -json web_ips | jq -r --arg n "$n" '.[$n]'); curl -fs "http://$ip" | grep -q "Hello from $n" || return 1; done; }
ids_differ() {
  local n ids=""
  for n in $names; do ids+="$(vm "$n" cat /etc/machine-id)"$'\n'; done
  [ "$(printf '%s' "$ids" | sort -u | grep -c .)" -eq "$(echo "$names" | grep -c .)" ]
}
no_drift() { tofu plan -detailed-exitcode -no-color > /dev/null; }    # exit code 0: the code, the state and the VMs agree

check "packer/ubuntu.pkr.hcl installs $extra"                  template_has_extra
check "the template is valid (packer validate)"                 template_valid
check "image v2 is in $images: qcow2, standalone"               v2_there
check "image v2 is readable by all (mode 0644)"                 v2_readable
check "image v1 is still there, older, and not the same file"   v1_kept
check "variables.tf: base_image is image v2"                    base_is_v2
check "virsh: every VM disk starts from image v2"               disks_on_v2
wait_ssh
check "$extra is installed on every VM"                         on_every_vm "dpkg-query -W $extra"
check "nginx is installed and enabled on every VM"              on_every_vm 'dpkg-query -W nginx && systemctl is-enabled nginx'
check "every VM has its own machine ID"                         ids_differ
check "every page says hello (from outside)"                    pages
check "tofu plan: No changes"                                   no_drift

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
