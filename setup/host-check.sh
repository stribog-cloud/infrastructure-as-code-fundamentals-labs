#!/usr/bin/env bash
# Host check for the "Infrastructure as Code, Fundamentals" labs.
# Read-only: changes nothing, asks for no password. Run it from any folder:
#   bash setup/host-check.sh
# Exit 0 = all eight checks passed. Every FAIL row says what is wrong and how to fix it.
# The firewall checks (6 and 7) can read the firewall rules only as root. They try
# "sudo -n", which never asks for a password: it works if you ran "sudo -v" a minute
# ago, and otherwise the check tells you what it could not read.
#
# The limits can be overridden to test the FAIL lines, for example:
#   HOSTCHECK_MIN_MEM_GIB=9999 bash setup/host-check.sh
#   HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=DROP bash setup/host-check.sh
#   HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=unreadable bash setup/host-check.sh
#   HOSTCHECK_UFW=on HOSTCHECK_UFW_STATUS=/path/to/ufw-status.txt \
#     bash setup/host-check.sh
#   HOSTCHECK_NETS="10.0.0.0/8 192.168.122.0/24" bash setup/host-check.sh
set -uo pipefail

# Measured 2026-11-26 on Ubuntu 26.04 (phase E lab runs): the capstone's four VMs use
# about 5.8 GiB; unit 9's README asks for 8 GiB free (dev 1 GiB, prod 2 x 2 GiB, one
# test VM, one practice VM, and QEMU's own overhead); unit 8's two golden images add
# about 10.4 GiB under /var/lib. The memory limit is 10 GiB, not 8: on a desktop the
# browser that plays the course, the editor and the terminal take 2 to 4 GiB more, and
# the lab runs failed (out of memory, or a VM that never got an address) with no margin.
MIN_MEM_GIB=${HOSTCHECK_MIN_MEM_GIB:-10}
MIN_DISK_GIB=${HOSTCHECK_MIN_DISK_GIB:-25}
DISK_PATH=${HOSTCHECK_DISK_PATH:-/var/lib}
KVM=${HOSTCHECK_KVM:-/dev/kvm}
OSREL=${HOSTCHECK_OSREL:-/etc/os-release}
CPUINFO=${HOSTCHECK_CPUINFO:-/proc/cpuinfo}
HOST_NAME=${HOSTCHECK_HOST:-cloud-images.ubuntu.com}
# Checks 6 to 8. Each override stands in for what the machine would report.
DOCKER=${HOSTCHECK_DOCKER:-}                  # yes | no (default: look at the machine)
FORWARD_POLICY=${HOSTCHECK_FORWARD_POLICY:-}  # ACCEPT | DROP | unreadable
UFW=${HOSTCHECK_UFW:-}                        # on | off
UFW_STATUS=${HOSTCHECK_UFW_STATUS:-}          # a file holding "ufw status verbose" text
NETS=${HOSTCHECK_NETS:-}                      # CIDRs to treat as present on the host

# Every network the labs build (unit 2 to 10), plus libvirt's own default network.
# 10.20.9 / 10.20.19 / 10.20.99 are unit 9's dev, prod and test; 10.20.10 and
# 10.20.110 are the capstone's front and back networks.
LAB_NETS="10.20.2.0/24 10.20.3.0/24 10.20.4.0/24 10.20.5.0/24 10.20.6.0/24
  10.20.7.0/24 10.20.8.0/24 10.20.9.0/24 10.20.10.0/24 10.20.19.0/24 10.20.99.0/24
  10.20.110.0/24 192.168.122.0/24"
TOTAL=8

failed=0
row() { # row <PASS|FAIL> <check> <what was found>
  printf '%-5s %s  %s\n' "$1" "$2" "$3"
  [ "$1" = PASS ] || failed=$((failed + 1))
}
fix() { # fix <one line of the plain fix>, printed under the FAIL row
  printf '      %s\n' "$1"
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

# 6. Docker. When Docker starts it sets the firewall's FORWARD policy to DROP (Docker
#    docs, "Docker with iptables"). The lab VMs sit behind libvirt's NAT, which needs
#    forwarding: a VM then gets an address but cannot reach the internet, so cloud-init
#    cannot install nginx, and the lab fails minutes later with no clue.
if [ -n "$DOCKER" ]; then
  docker_on=$([ "$DOCKER" = yes ] && echo 1 || echo 0)
elif systemctl is-active --quiet docker 2>/dev/null \
  || systemctl is-enabled --quiet docker 2>/dev/null \
  || ip link show docker0 >/dev/null 2>&1; then
  docker_on=1
else
  docker_on=0
fi
if [ "$docker_on" = 0 ]; then
  row PASS "6 docker" "Docker is not running here"
else
  policy=$FORWARD_POLICY
  accepts=0
  if [ -z "$policy" ]; then
    rules=$(sudo -n iptables -S 2>/dev/null) || rules=""
    policy=$(awk '$1 == "-P" && $2 == "FORWARD" {print $3}' <<<"$rules")
    # A rule that accepts the libvirt bridges (virbr...) in either direction.
    grep -E -q -- '^-A .*-[io] virbr[^ ]* .*-j ACCEPT' <<<"$rules" && accepts=1
  elif [ "$policy" = unreadable ]; then
    policy=""    # stands in for a machine where "sudo -n" is refused
  fi
  if [ "$policy" = ACCEPT ] || [ "$accepts" = 1 ]; then
    row PASS "6 docker" "Docker is on, but the firewall lets the lab networks through"
  else
    if [ -z "$policy" ]; then
      row FAIL "6 docker" \
        "Docker is on, and this check cannot read the firewall without a password"
      fix "Docker sets the FORWARD policy to DROP. Fix it as below, or run 'sudo -v'"
      fix "and this check again, and it will look."
    else
      row FAIL "6 docker" \
        "Docker is on and the FORWARD policy is $policy: lab VMs get no internet"
    fi
    fix "Fix, until the next reboot (one line each; they let the lab bridges through):"
    fix "  sudo iptables -I DOCKER-USER -i virbr+ -j ACCEPT"
    fix "  sudo iptables -I DOCKER-USER -o virbr+ -j ACCEPT"
    fix "Fix, for good: put  \"ip-forward-no-drop\": true  in /etc/docker/daemon.json,"
    fix "  then: sudo systemctl restart docker && sudo iptables -P FORWARD ACCEPT"
    fix "Or stop Docker while you do the labs: sudo systemctl stop docker docker.socket"
    fix "  and reboot. See TROUBLESHOOTING.md."
  fi
fi

# 7. ufw (Ubuntu's firewall front end). When it is on, its rules block what a lab VM
#    needs from the host: DHCP and DNS from the libvirt bridge (the VM never gets an
#    address, "virsh domifaddr" stays empty) and forwarded traffic (no internet).
if [ -n "$UFW" ]; then
  ufw_on=$([ "$UFW" = on ] && echo 1 || echo 0)
elif grep -qi '^ENABLED=yes' /etc/ufw/ufw.conf 2>/dev/null \
  && systemctl is-active --quiet ufw 2>/dev/null; then
  ufw_on=1
else
  ufw_on=0
fi
if [ "$ufw_on" = 0 ]; then
  row PASS "7 ufw" "ufw is off"
else
  if [ -n "$UFW_STATUS" ]; then
    status=$(cat "$UFW_STATUS" 2>/dev/null) || status=""
  else
    status=$(sudo -n ufw status verbose 2>/dev/null) || status=""
  fi
  # The fix below adds rules for the lab address range, so look for those rules.
  if grep -q '10\.20\.0\.0/16' <<<"$status" \
    && grep -q '192\.168\.122\.0/24' <<<"$status"; then
    row PASS "7 ufw" "ufw is on, with rules that let the lab networks through"
  else
    if [ -z "$status" ]; then
      row FAIL "7 ufw" \
        "ufw is on and this check cannot read its rules without a password"
      fix "Fix it as below (safe to repeat), or run 'sudo -v' and this check again."
    else
      row FAIL "7 ufw" "ufw is on and has no rules for the lab networks"
    fi
    fix "Fix: let the lab address range in, and let its traffic be forwarded:"
    fix "  sudo ufw allow from 10.20.0.0/16"
    fix "  sudo ufw allow from 192.168.122.0/24"
    fix "  sudo ufw route allow from 10.20.0.0/16"
    fix "  sudo ufw route allow from 192.168.122.0/24"
    fix "  sudo ufw route allow to 10.20.0.0/16"
    fix "  sudo ufw route allow to 192.168.122.0/24"
    fix "Or switch it off while you do the labs: sudo ufw disable"
    fix "See TROUBLESHOOTING.md."
  fi
fi

# 8. No other network on this machine overlaps a lab network. A VPN, a company network
#    or a home router that already uses 10.x.x.x or 192.168.122.x makes the lab's VMs
#    unreachable, or makes the host send their traffic the wrong way. libvirt's own
#    bridges (virbr...) and the VMs' ports (vnet...) are not counted: they are ours.
ip2int() {
  local IFS=.
  # shellcheck disable=SC2086  # splitting on the dots is the point
  set -- $1
  echo $(( ($1 << 24) + ($2 << 16) + ($3 << 8) + $4 ))
}
int2ip() {
  echo "$(( $1 >> 24 )).$(( ($1 >> 16) & 255 )).$(( ($1 >> 8) & 255 )).$(( $1 & 255 ))"
}
overlap() { # overlap <cidr> <cidr>: true if the two networks share an address
  local a=${1%/*} la=${1#*/} b=${2%/*} lb=${2#*/} l m
  [ "$1" = "${1#*/}" ] && la=32
  [ "$2" = "${2#*/}" ] && lb=32
  l=$(( la < lb ? la : lb ))
  m=$(( l == 0 ? 0 : (0xFFFFFFFF << (32 - l)) & 0xFFFFFFFF ))
  [ $(( $(ip2int "$a") & m )) -eq $(( $(ip2int "$b") & m )) ]
}
present=""   # "<cidr> <where>" per line
if [ -n "$NETS" ]; then
  for c in $NETS; do present+="$c override"$'\n'; done
else
  # Routes, from every routing table (VPN clients keep theirs outside the main one).
  while read -r dest rest; do
    case $dest in local | broadcast | multicast | anycast | default | "")
      continue ;;
    esac
    case $dest in unreachable | blackhole | prohibit | throw) dest=${rest%% *} ;; esac
    [[ $dest == [0-9]* ]] || continue
    dev=$(sed -n 's/.* dev \([^ ]*\).*/\1/p' <<<" $rest")
    case $dev in virbr* | vnet* | lo) continue ;; esac
    present+="$dest ${dev:-?}"$'\n'
  done < <(ip -4 route show table all 2>/dev/null)
  # Addresses: the network each one belongs to.
  while read -r _ dev _ cidr _; do
    case $dev in virbr* | vnet* | lo) continue ;; esac
    a=${cidr%/*}; l=${cidr#*/}
    m=$(( l == 0 ? 0 : (0xFFFFFFFF << (32 - l)) & 0xFFFFFFFF ))
    n=$(( $(ip2int "$a") & m ))
    present+="$(int2ip "$n")/$l $dev"$'\n'
  done < <(ip -4 -o addr show 2>/dev/null)
fi
clash=""
while read -r cidr where; do
  [ -n "$cidr" ] || continue
  for lab in $LAB_NETS; do
    if overlap "$cidr" "$lab"; then
      clash+="$cidr on $where overlaps $lab; "
      break
    fi
  done
done <<<"$present"
if [ -z "$clash" ]; then
  row PASS "8 networks" "nothing here overlaps 10.20.x.0/24 or 192.168.122.0/24"
else
  row FAIL "8 networks" "${clash%; }"
  fix "The labs use these networks: 10.20.2.0/24 to 10.20.10.0/24, 10.20.19.0/24,"
  fix "  10.20.99.0/24, 10.20.110.0/24, and libvirt's default 192.168.122.0/24."
  fix "Fix: disconnect the VPN (or the other network) while you do the labs. Look with:"
  fix "  ip -4 route; ip -4 addr"
  fix "If you cannot, ask for help (see TROUBLESHOOTING.md): the labs use these ranges"
  fix "  in their code, so they cannot be changed from here."
fi

if [ "$failed" -eq 0 ]; then
  echo "All $TOTAL checks passed."
else
  echo "$failed of $TOTAL checks failed."
fi
[ "$failed" -eq 0 ]
