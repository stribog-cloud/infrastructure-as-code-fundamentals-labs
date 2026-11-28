#!/usr/bin/env bash
# Usage: tests/host-check-fail-text.sh   The FAIL lines of host-check checks 6 (Docker)
# and 7 (ufw) show only narrow fixes: rules for the lab bridges (virbr+). They never
# tell the learner to switch a firewall or any security control off. Runs host-check
# with the HOSTCHECK_* fake inputs (a fake ufw on nftables with no lab rules, an
# unreadable ufw, Docker with FORWARD DROP) and checks the text. Then it greps the
# docs and scripts a learner reads for the phrases that were removed (owner decision
# 2026-11-28). Static: no tofu, no libvirt, no root.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo" || exit 1
fail=0
ok() { echo "PASS  $1"; }
bad() { echo "FAIL  $1"; fail=1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# Fake "ufw status verbose": on, deny incoming, deny routed, only ssh allowed.
cat > "$tmp/ufw-norules.txt" <<'TXT'
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), deny (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW IN    Anywhere
TXT

# Fake "iptables -S": Docker's DROP, with and without the fix's two lab-bridge rules.
cat > "$tmp/ipt-drop.txt" <<'TXT'
-P INPUT ACCEPT
-P FORWARD DROP
-P OUTPUT ACCEPT
-N DOCKER-USER
-A FORWARD -j DOCKER-USER
-A DOCKER-USER -j RETURN
TXT
cat > "$tmp/ipt-fixed.txt" <<'TXT'
-P INPUT ACCEPT
-P FORWARD DROP
-P OUTPUT ACCEPT
-N DOCKER-USER
-A FORWARD -j DOCKER-USER
-A DOCKER-USER -o virbr+ -j ACCEPT
-A DOCKER-USER -i virbr+ -j ACCEPT
-A DOCKER-USER -j RETURN
TXT
grep -v -e '-o virbr' "$tmp/ipt-fixed.txt" > "$tmp/ipt-half.txt"

# rows <label> <env...>: host-check's output from the row "<label>" to the next row.
rows() {
  local label=$1; shift
  env "$@" bash setup/host-check.sh 2> /dev/null |
    awk -v l="$label" '/^(PASS|FAIL) / {on = (index($0, l) > 0)} on'
}
common="HOSTCHECK_LIBVIRT_BACKEND=nftables"

u=$(rows "7 ufw" $common HOSTCHECK_UFW=on HOSTCHECK_UFW_STATUS="$tmp/ufw-norules.txt")
echo "$u" | grep -q '^FAIL  7 ufw  ufw is on, libvirt uses nftables, and ufw has no lab rules' &&
  ok "check 7: FAIL on ufw + nftables + no lab rules" || bad "check 7 did not FAIL"
for r in "sudo ufw allow in on virbr+" "sudo ufw route allow in on virbr+" \
  "sudo ufw route allow out on virbr+"; do
  echo "$u" | grep -qF "$r" && ok "check 7 shows: $r" || bad "check 7 misses: $r"
done

u2=$(rows "7 ufw" $common HOSTCHECK_UFW=on HOSTCHECK_UFW_STATUS="$tmp/missing")
echo "$u2" | grep -q '^FAIL  7 ufw  .*cannot read' && ok "check 7: FAIL when ufw unreadable" ||
  bad "check 7 unreadable case did not FAIL"

d=$(rows "6 docker" $common HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=DROP)
echo "$d" | grep -q '^FAIL  6 docker' && ok "check 6: FAIL on Docker FORWARD DROP + nftables" ||
  bad "check 6 did not FAIL"
d2=$(rows "6 docker" $common HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=unreadable)
echo "$d2" | grep -q '^FAIL  6 docker' && ok "check 6: FAIL when firewall unreadable" ||
  bad "check 6 unreadable case did not FAIL"
d4=$(rows "6 docker" $common HOSTCHECK_DOCKER=yes HOSTCHECK_IPTABLES_S="$tmp/ipt-drop.txt")
echo "$d4" | grep -q '^FAIL  6 docker  Docker set FORWARD to DROP' &&
  ok "check 6: FAIL on a real-looking DROP with no lab rules" || bad "check 6 iptables-S DROP did not FAIL"
d5=$(rows "6 docker" $common HOSTCHECK_DOCKER=yes HOSTCHECK_IPTABLES_S="$tmp/ipt-fixed.txt")
echo "$d5" | grep -q '^PASS  6 docker' && ok "check 6: PASS once both lab-bridge rules are in" ||
  bad "check 6 does not recognise the fixed state"
d6=$(rows "6 docker" $common HOSTCHECK_DOCKER=yes HOSTCHECK_IPTABLES_S="$tmp/ipt-half.txt")
echo "$d6" | grep -q '^FAIL  6 docker' && ok "check 6: FAIL with only the in rule" ||
  bad "check 6 passes with one rule missing"
for r in "sudo iptables -I DOCKER-USER -i virbr+ -j ACCEPT" "sudo iptables -I DOCKER-USER -o virbr+ -j ACCEPT"; do
  echo "$d" | grep -qF "$r" && ok "check 6 shows: $r" || bad "check 6 misses: $r"
done
d3=$(rows "6 docker" $common HOSTCHECK_DOCKER=yes HOSTCHECK_FORWARD_POLICY=DROP \
  HOSTCHECK_LIBVIRT_BACKEND=iptables)
echo "$d3" | grep -q '^PASS  6 docker' && ok "check 6: PASS with libvirt on iptables" ||
  bad "check 6 iptables case did not PASS"

# No FAIL text may offer to switch a firewall, Docker or any security control off.
all="$u
$u2
$d
$d2
$d4
$d6"
if echo "$all" | grep -qiE 'ufw disable|ufw off|switch (it|ufw|the firewall) off|systemctl (stop|disable)|stop docker|turn .* off|iptables -F|disable|FORWARD ACCEPT|ip-forward-no-drop'; then
  bad "a FAIL line offers to switch something off:"; echo "$all" | grep -iE 'disable|off|stop|iptables -F'
else
  ok "no FAIL line offers to switch a firewall or Docker off"
fi

# The learner-facing docs and setup scripts never say it either.
pat='ufw disable|ufw off|switch (it|ufw|the firewall) off|stop Docker while|systemctl stop docker|iptables -F|setenforce 0|FORWARD ACCEPT|ip-forward-no-drop'
if grep -rniE "$pat" README.md TROUBLESHOOTING.md setup labs --include='*.md' --include='*.sh' \
  --include='*.txt' 2> /dev/null; then
  bad "docs or scripts still offer to switch a security control off"
else
  ok "no README, TROUBLESHOOTING, setup or lab file offers to switch one off"
fi
[ "$fail" -eq 0 ] && echo "RESULT: PASS" || { echo "RESULT: FAIL"; exit 1; }
