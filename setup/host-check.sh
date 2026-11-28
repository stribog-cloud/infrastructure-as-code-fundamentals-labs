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
#   HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=DROP \
#     HOSTCHECK_LIBVIRT_BACKEND=nftables bash setup/host-check.sh
#   HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=unreadable \
#     HOSTCHECK_LIBVIRT_BACKEND=nftables bash setup/host-check.sh
#   HOSTCHECK_DOCKER=yes HOSTCHECK_LIBVIRT_BACKEND=nftables \
#     HOSTCHECK_IPTABLES_S=/path/to/iptables-S.txt bash setup/host-check.sh
#   HOSTCHECK_UFW=on HOSTCHECK_UFW_STATUS=/path/to/ufw-status.txt \
#     bash setup/host-check.sh
#   HOSTCHECK_NETS="10.0.0.0/8 192.168.122.0/24" bash setup/host-check.sh
#   HOSTCHECK_LAB_NAMES="network dev-net" bash setup/host-check.sh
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
# Packer's images (about 2.4 GiB each, units 8 and 10) and the lab folders live in your
# home folder, not under /var/lib: check it too.
MIN_HOME_GIB=${HOSTCHECK_MIN_HOME_GIB:-8}
HOME_PATH=${HOSTCHECK_HOME_PATH:-$HOME}
# The state store (unit 7 on) keeps its data under /srv.
MIN_SRV_GIB=${HOSTCHECK_MIN_SRV_GIB:-2}
SRV_PATH=${HOSTCHECK_SRV_PATH:-/srv}
# Four VMs run at once in the capstone, each with 2 vCPUs: fewer than 4 cores is slow.
MIN_CPUS=${HOSTCHECK_MIN_CPUS:-4}
CPUS=${HOSTCHECK_CPUS:-$(nproc 2>/dev/null || echo 0)}
KVM=${HOSTCHECK_KVM:-/dev/kvm}
OSREL=${HOSTCHECK_OSREL:-/etc/os-release}
CPUINFO=${HOSTCHECK_CPUINFO:-/proc/cpuinfo}
HOST_NAME=${HOSTCHECK_HOST:-cloud-images.ubuntu.com}
# Checks 6 to 8. Each override stands in for what the machine would report.
DOCKER=${HOSTCHECK_DOCKER:-}                  # yes | no (default: look at the machine)
FORWARD_POLICY=${HOSTCHECK_FORWARD_POLICY:-}  # ACCEPT | DROP | unreadable
LIBVIRT_BACKEND=${HOSTCHECK_LIBVIRT_BACKEND:-}  # nftables | iptables
IPTABLES_S=${HOSTCHECK_IPTABLES_S:-}          # a file holding "iptables -S" text
UFW=${HOSTCHECK_UFW:-}                        # on | off
UFW_STATUS=${HOSTCHECK_UFW_STATUS:-}          # a file holding "ufw status verbose" text
NETS=${HOSTCHECK_NETS:-}                      # CIDRs to treat as present on the host
LAB_NAMES=${HOSTCHECK_LAB_NAMES:-}            # "<kind> <name>" to treat as present

# Every network the labs build (unit 2 to 10), plus libvirt's own default network.
# 10.20.9 / 10.20.19 / 10.20.99 are unit 9's dev, prod and test; 10.20.10 and
# 10.20.110 are the capstone's front and back networks.
LAB_NETS="10.20.2.0/24 10.20.3.0/24 10.20.4.0/24 10.20.5.0/24 10.20.6.0/24
  10.20.7.0/24 10.20.8.0/24 10.20.9.0/24 10.20.10.0/24 10.20.19.0/24 10.20.99.0/24
  10.20.110.0/24 192.168.122.0/24"
TOTAL=8

failed=0
warned=0
row() { # row <PASS|WARN|FAIL> <check> <what was found>; WARN passes, with a note
  printf '%-5s %s  %s\n' "$1" "$2" "$3"
  case $1 in PASS) ;; WARN) warned=$((warned + 1)) ;; *) failed=$((failed + 1)) ;; esac
}
fix() { # fix <one line of the plain fix>, printed under the FAIL or WARN row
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
  row PASS "2 virtualisation" "switched on: $n CPU threads can run VMs in hardware"
else
  row FAIL "2 virtualisation" \
    "off: switch on Intel VT-x or AMD-V in the firmware settings (BIOS), then reboot"
fi

# 3. The KVM device exists: /dev/kvm is the door libvirt uses to run VMs in hardware
if [ -c "$KVM" ]; then
  row PASS "3 KVM device" "$KVM is there: libvirt can run VMs at full speed"
else
  row FAIL "3 KVM device" "$KVM is missing: VMs cannot run at full speed; fix check 2"
fi

# 4. Names resolve
if addr=$(getent hosts "$HOST_NAME" | head -n 1) && [ -n "$addr" ]; then
  row PASS "4 names" "$addr"
else
  row FAIL "4 names" "$HOST_NAME does not resolve: check your internet connection"
fi

# 5. Enough free memory, processor cores and disk
mem_kb=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null)
mem_gib=$(( ${mem_kb:-0} / 1048576 ))
disk_gib=$(df -P -BG "$DISK_PATH" 2>/dev/null | awk 'NR==2 {gsub("G","",$4); print $4}')
home_gib=$(df -P -BG "$HOME_PATH" 2>/dev/null | awk 'NR==2 {gsub("G","",$4); print $4}')
srv_gib=$(df -P -BG "$SRV_PATH" 2>/dev/null | awk 'NR==2 {gsub("G","",$4); print $4}')
msg="$mem_gib GiB memory free (need $MIN_MEM_GIB), $CPUS cores (need $MIN_CPUS)"
dmsg="disk: ${disk_gib:-0} GiB free in $DISK_PATH (need $MIN_DISK_GIB),"
dmsg+=" ${home_gib:-0} GiB in your home folder (need $MIN_HOME_GIB)"
dmsg2="disk: ${srv_gib:-0} GiB free in $SRV_PATH, for a later unit (need $MIN_SRV_GIB)"
if [ "$mem_gib" -ge "$MIN_MEM_GIB" ] && [ "${CPUS:-0}" -ge "$MIN_CPUS" ] &&
  [ "${disk_gib:-0}" -ge "$MIN_DISK_GIB" ] &&
  [ "${home_gib:-0}" -ge "$MIN_HOME_GIB" ] &&
  [ "${srv_gib:-0}" -ge "$MIN_SRV_GIB" ]; then
  row PASS "5 memory, cpus, disk" "$msg"
else
  row FAIL "5 memory, cpus, disk" "$msg"
fi
fix "$dmsg"
fix "$dmsg2"

# Which firewall rules does libvirt use? Checks 6 and 7 both depend on it (see below).
# "nftables" if libvirt's config says so or its nftables table exists, else "iptables"
# (the default on Ubuntu 26.04). The nft table can be read only as root: "sudo -n".
backend=$LIBVIRT_BACKEND
if [ -z "$backend" ]; then
  backend=iptables
  grep -E -q '^[[:space:]]*firewall_backend[[:space:]]*=[[:space:]]*"nftables"' \
    /etc/libvirt/network.conf 2>/dev/null && backend=nftables
  tables=$(sudo -n nft list tables 2>/dev/null) || tables=""
  grep -q libvirt_network <<<"$tables" && backend=nftables
fi

# 6. Docker. When Docker starts while IP forwarding is still off, it switches forwarding
#    on and sets the firewall's FORWARD policy to DROP (Docker docs, "Docker with
#    iptables"). The lab VMs sit behind libvirt's NAT, which needs forwarding. Measured
#    2026-11-27 on Ubuntu 26.04 (libvirt 12, Docker 29):
#      - libvirt's default firewall rules (iptables backend) are in the same FORWARD
#        chain and accept the lab bridges: the VMs keep their internet, DROP or not;
#      - with firewall_backend = "nftables" in /etc/libvirt/network.conf, libvirt's
#        rules sit in a separate table, Docker's DROP still applies, and a VM gets an
#        address but no internet: cloud-init cannot install nginx, and the lab fails
#        minutes later with no clue.
#    So the row fails only for DROP with libvirt on nftables and no rule accepting the
#    lab bridges. Docker alone is not a failure.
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
    if [ -n "$IPTABLES_S" ]; then rules=$(cat "$IPTABLES_S" 2>/dev/null) || rules=""
    else rules=$(sudo -n iptables -S 2>/dev/null) || rules=""; fi
    policy=$(awk '$1 == "-P" && $2 == "FORWARD" {print $3}' <<<"$rules")
    # Rules that accept the libvirt bridges (virbr...), one in and one out: the two
    # lines of the fix below.
    grep -E -q -- '^-A .*-i virbr[^ ]* .*-j ACCEPT' <<<"$rules" &&
      grep -E -q -- '^-A .*-o virbr[^ ]* .*-j ACCEPT' <<<"$rules" && accepts=1
  elif [ "$policy" = unreadable ]; then
    policy=""    # stands in for a machine where "sudo -n" is refused
  fi
  if [ "$policy" = ACCEPT ] || [ "$accepts" = 1 ]; then
    row PASS "6 docker" "Docker is on, and the firewall lets the lab networks through"
  elif [ "$backend" != nftables ]; then
    row PASS "6 docker" "Docker is on; libvirt's own firewall rules let the labs pass"
  else
    if [ -z "$policy" ]; then
      row FAIL "6 docker" \
        "Docker is on, libvirt uses nftables, and the firewall is unreadable here"
      fix "Docker can set the FORWARD policy to DROP, which cuts the lab VMs off. Run"
      fix "'sudo -v' (one password) and this check again, and it will look. Or apply"
      fix "the fix below, which does no harm if the policy is fine."
    else
      row FAIL "6 docker" \
        "Docker set FORWARD to $policy, libvirt uses nftables: VMs get no internet"
    fi
    fix "Fix: let only the lab bridges through Docker's DROP (one line each):"
    fix "  sudo iptables -I DOCKER-USER -i virbr+ -j ACCEPT"
    fix "  sudo iptables -I DOCKER-USER -o virbr+ -j ACCEPT"
    fix "They last until the next reboot: run the two lines again then."
    fix "See TROUBLESHOOTING.md."
  fi
fi

# 7. ufw (Ubuntu's firewall front end). Same story as Docker (check 6), measured the
#    same day: with libvirt's default iptables rules, which sit above ufw's in the same
#    chains, a lab VM gets its address and its internet with ufw on. With libvirt on
#    nftables, ufw's rules (default: deny incoming, deny routed) still apply on top of
#    libvirt's: DHCP and DNS from the lab bridge are refused ("virsh domifaddr" stays
#    empty, the lab gives up waiting for the address) and forwarded traffic is refused.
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
  # The fix below adds rules for the lab bridges (virbr...), so look for those rules.
  if grep -q 'virbr+' <<<"$status" && grep -q 'FWD' <<<"$status"; then
    row PASS "7 ufw" "ufw is on, with rules that let the lab networks through"
  elif [ "$backend" != nftables ]; then
    row PASS "7 ufw" "ufw is on; libvirt's own firewall rules let the labs pass"
  else
    if [ -z "$status" ]; then
      row FAIL "7 ufw" \
        "ufw is on, libvirt uses nftables, and this check cannot read ufw's rules"
      fix "Fix it as below (safe to repeat), or run 'sudo -v' and this check again."
    else
      row FAIL "7 ufw" "ufw is on, libvirt uses nftables, and ufw has no lab rules"
    fi
    fix "Fix: let in what comes from the lab networks, and let it be forwarded:"
    fix "  sudo ufw allow in on virbr+"
    fix "  sudo ufw route allow in on virbr+"
    fix "  sudo ufw route allow out on virbr+"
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
  for c in $NETS; do present+="$c HOSTCHECK_NETS"$'\n'; done
else
  # Routes, from every routing table (VPN clients keep theirs outside the main one).
  while read -r dest rest; do
    case $dest in local | broadcast | multicast | anycast | default | "")
      continue ;;
    esac
    case $dest in unreachable | blackhole | prohibit | throw) dest=${rest%% *} ;; esac
    [[ $dest == [0-9]* ]] || continue
    # A VPN that sends everything through itself adds 0.0.0.0/1 and 128.0.0.0/1: they
    # cover every lab network, but the more specific lab routes still win. Skip them.
    [ "${dest#*/}" != "$dest" ] && [ "${dest#*/}" -lt 8 ] && continue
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
# The same network is often seen twice, as a route and as an address: list it once.
present=$(awk '!seen[$0]++' <<<"$present")
clashes=()
while read -r cidr where; do
  [ -n "$cidr" ] || continue
  for lab in $LAB_NETS; do
    if overlap "$cidr" "$lab"; then
      clashes+=("$cidr on $where overlaps $lab")
      break
    fi
  done
done <<<"$present"
# ...and no VM, volume, network or pool here has the exact name of a lab's object: each
# lab's cleanup.sh removes its objects by name. cleanup.sh --list prints the ones that
# exist; it changes nothing and asks for no password. A name in use is a WARN, not a
# FAIL: in the middle of the course it is the learner's own work in that lab.
named=()
units=()
if [ -n "$LAB_NAMES" ]; then
  named+=("$LAB_NAMES (HOSTCHECK_LAB_NAMES)")
else
  for c in "$(dirname "$0")"/../labs/[0-9]*/cleanup.sh; do
    [ -f "$c" ] || continue
    u=$(basename "$(dirname "$c")")
    n0=${#named[@]}
    while read -r kind name; do named+=("$kind $name (a name of $u)"); done < <(
      bash "$c" --list 2>/dev/null |
        awk '$1 ~ /^(VM|volume|network|pool)$/ && (NF == 2 || $3 == "has") {
          print $1, $2 }')
    [ "${#named[@]}" -gt "$n0" ] && units+=("$u")
  done
fi
name_note() {   # the lines under the WARN: whose names, and how to start clean
  local u
  if [ "${#units[@]}" -eq 0 ]; then
    fix "If they are yours, rename them or move them to another machine before you"
    fix "  do the labs."
    return
  fi
  for u in "${units[@]}"; do
    fix "Expected while you do $u: it is your own work in that lab. For a clean"
    fix "  start, see the list with: bash labs/$u/cleanup.sh --list"
    fix "  then run ./cleanup.sh in that lab's work folder."
  done
  fix "If they are yours (not the course's), rename them: that lab's cleanup.sh"
  fix "  removes objects by these names."
}
if [ "${#clashes[@]}" -eq 0 ] && [ "${#named[@]}" -eq 0 ]; then
  row PASS "8 networks" "nothing here overlaps 10.20.x.0/24 or 192.168.122.0/24"
elif [ "${#clashes[@]}" -eq 0 ]; then
  row WARN "8 networks" "no overlap; a lab's name is in use: ${named[0]}"
  for c in "${named[@]:1}"; do fix "and ${c}"; done
  name_note
else
  row FAIL "8 networks" "${clashes[0]}"
  for c in "${clashes[@]:1}"; do fix "and $c"; done
  fix "The labs use these networks: 10.20.2.0/24 to 10.20.10.0/24, 10.20.19.0/24,"
  fix "  10.20.99.0/24, 10.20.110.0/24, and libvirt's default 192.168.122.0/24."
  fix "Fix: disconnect the VPN (or the other network) while you do the labs. Look with:"
  fix "  ip -4 route; ip -4 addr"
  fix "If you cannot, ask for help (see TROUBLESHOOTING.md): the labs use these ranges"
  fix "  in their code, so they cannot be changed from here."
  for c in "${named[@]}"; do fix "Also, a lab's name is in use: $c"; done
  [ "${#named[@]}" -eq 0 ] || name_note
fi

if [ "$failed" -eq 0 ] && [ "$warned" -gt 0 ]; then
  echo "All $TOTAL checks passed ($warned with a note: read the WARN row)."
elif [ "$failed" -eq 0 ]; then
  echo "All $TOTAL checks passed."
else
  echo "$failed of $TOTAL checks failed."
fi
[ "$failed" -eq 0 ]
