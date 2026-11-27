#!/usr/bin/env bash
# Host check for the "Infrastructure as Code, Fundamentals" labs.
# Read-only: changes nothing, asks for no password. Run it from any folder:
#   bash setup/host-check.sh
# Exit 0 = all five checks passed.
# The limits can be overridden to test the FAIL lines, for example:
#   HOSTCHECK_MIN_MEM_GIB=9999 bash setup/host-check.sh
set -uo pipefail

# Measured 2026-11-26 on Ubuntu 26.04 (phase E lab runs): the capstone's four VMs use
# about 5.8 GiB; unit 8's two golden images add about 10.4 GiB under /var/lib. The
# limits leave room for the desktop and a margin.
MIN_MEM_GIB=${HOSTCHECK_MIN_MEM_GIB:-8}
MIN_DISK_GIB=${HOSTCHECK_MIN_DISK_GIB:-25}
DISK_PATH=${HOSTCHECK_DISK_PATH:-/var/lib}
KVM=${HOSTCHECK_KVM:-/dev/kvm}
OSREL=${HOSTCHECK_OSREL:-/etc/os-release}
CPUINFO=${HOSTCHECK_CPUINFO:-/proc/cpuinfo}
HOST_NAME=${HOSTCHECK_HOST:-cloud-images.ubuntu.com}

failed=0
row() { # row <PASS|FAIL> <check> <what was found>
  printf '%-5s %s  %s\n' "$1" "$2" "$3"
  [ "$1" = PASS ] || failed=$((failed + 1))
}

echo "Host check"

# 1. x86-64, Ubuntu 26.04 LTS, sudo
arch=$(uname -m)
# shellcheck source=/dev/null
id_os=$(. "$OSREL" 2>/dev/null; echo "${ID:-unknown} ${VERSION_ID:-unknown}")
if [ "$arch" = x86_64 ] && [ "$id_os" = "ubuntu 26.04" ] \
  && command -v sudo >/dev/null 2>&1 \
  && [[ " $(id -nG) " == *" sudo "* || " $(id -nG) " == *" admin "* \
    || $(id -u) -eq 0 ]]; then
  row PASS "1 system" "$arch, Ubuntu 26.04, sudo available"
else
  row FAIL "1 system" \
    "found $arch, $id_os (need x86_64, Ubuntu 26.04, and your user in the sudo group)"
fi

# 2. Hardware virtualisation switched on in the firmware (Intel VT-x = vmx, AMD-V = svm)
n=$(grep -c -e vmx -e svm "$CPUINFO" 2>/dev/null || true)
if [ "${n:-0}" -gt 0 ]; then
  row PASS "2 virtualisation" "$n CPU threads report vmx or svm"
else
  row FAIL "2 virtualisation" \
    "no vmx or svm flag: switch on Intel VT-x or AMD-V in the firmware settings"
fi

# 3. The KVM device exists
if [ -c "$KVM" ]; then
  row PASS "3 /dev/kvm" "$(ls -l "$KVM")"
else
  row FAIL "3 /dev/kvm" "$KVM is missing: check check 2, then reboot"
fi

# 4. Names resolve
if addr=$(getent hosts "$HOST_NAME" | head -n 1) && [ -n "$addr" ]; then
  row PASS "4 names" "$addr"
else
  row FAIL "4 names" "$HOST_NAME does not resolve: check your internet connection"
fi

# 5. Enough free memory and disk
mem_kb=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null)
mem_gib=$(( ${mem_kb:-0} / 1048576 ))
disk_gib=$(df -P -BG "$DISK_PATH" 2>/dev/null | awk 'NR==2 {gsub("G","",$4); print $4}')
if [ "$mem_gib" -ge "$MIN_MEM_GIB" ] && [ "${disk_gib:-0}" -ge "$MIN_DISK_GIB" ]; then
  msg="$mem_gib GiB memory available (need $MIN_MEM_GIB),"
  msg+=" $disk_gib GiB free in $DISK_PATH (need $MIN_DISK_GIB)"
  row PASS "5 memory, disk" "$msg"
else
  msg="$mem_gib GiB memory available (need $MIN_MEM_GIB),"
  msg+=" ${disk_gib:-0} GiB free in $DISK_PATH (need $MIN_DISK_GIB)"
  row FAIL "5 memory, disk" "$msg"
fi

if [ "$failed" -eq 0 ]; then
  echo "All 5 checks passed."
else
  echo "$failed of 5 checks failed."
fi
[ "$failed" -eq 0 ]
