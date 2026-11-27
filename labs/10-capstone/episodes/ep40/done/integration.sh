#!/usr/bin/env bash
# Usage: ./integration.sh   The capstone's integration test: does the load balancer
# survive the loss of a web server? Run it on a healthy stack, after tofu apply and the
# playbook. It CHANGES POWER STATE and puts it back: it shuts the first web server down,
# checks that the load balancer still answers from the others, starts it again and
# checks that the load balancer answers from every web server again. (check.sh stays
# read-only: it is the final assessment.) Prints PASS or FAIL for each step, then
# RESULT. Needs at least two web servers.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, store/ and .terraform live in this folder
source ./vm.sh              # defines vm(): ssh to a machine, by name (vm db <command>)
[ -f store/.env ] && source store/.env    # the store's keys, for tofu (never printed)
fail=0
say() { # say <exit code> <label>
  if [ "$1" -eq 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; fail=1; fi
}
v() { virsh -c qemu:///system "$@"; }

lb_ip=$(tofu output -raw lb_ip) || {
  echo "FAIL  tofu output lb_ip (run tofu apply first)"; echo "RESULT: FAIL"; exit 1
}
webs=$(tofu output -json web_ips | jq -r 'keys[]' | sort)
first=$(echo "$webs" | head -n 1)
others=$(echo "$webs" | tail -n +2 | tr '\n' ' ')
prefix=$(tofu output -raw back_network); prefix=${prefix%-back}   # cap-back: cap
dom="$prefix-$first"
if [ -z "$others" ]; then
  echo "FAIL  needs at least two web servers"; echo "RESULT: FAIL"; exit 1
fi

# Whatever happens, leave the web server running.
restore() { [ "$(v domstate "$dom")" = running ] || v start "$dom" > /dev/null; }
trap restore EXIT

# answers <n>: the names of the web servers that answered n requests, in turn.
answers() {
  local i
  for i in $(seq "$1"); do
    curl -fs --max-time 10 "http://$lb_ip" |
      sed -n 's|.*Hello from \([a-z0-9-]*\).*|\1|p'
  done
}
# every_web_answers: four requests name every web server.
every_web_answers() {
  [ "$(answers 4 | sort -u | tr '\n' ' ')" = "$(echo $webs) " ]
}
# wait_until <seconds> <command...>
wait_until() {
  local t=$1 i; shift
  for i in $(seq "$t"); do "$@" && return 0; sleep 1; done
  return 1
}
shut_off() { [ "$(v domstate "$dom")" = "shut off" ]; }

# 1. The healthy stack: every web server answers.
every_web_answers
say $? "lb: both web servers answer ($(echo $webs))"

# 2. Lose a web server: ask the guest to power off, as the power button does.
v shutdown "$dom" > /dev/null
wait_until 90 shut_off
say $? "$dom is shut off"

# 3. The load balancer still answers, from the others only, and none of the four
#    requests takes more than 10 s (the load balancer gives up on a dead server after 2
#    s: proxy_connect_timeout in roles/lb/templates/default.j2).
survivors() {
  local i t0 got
  for i in 1 2 3 4; do
    t0=$SECONDS
    got=$(answers 1)
    if [ -z "$got" ] || [ $((SECONDS - t0)) -gt 10 ]; then
      echo "request $i: '$got'"; return 1
    fi
    echo "$got"
  done | sort -u | tr '\n' ' ' > /tmp/integration-survivors.txt
  [ "$(cat /tmp/integration-survivors.txt)" = "$others" ]
}
survivors
say $? "lb: with $first down, $(echo $others) answers every request within 10 s"

# 4. Bring it back: start the VM and wait until it answers over ssh.
v start "$dom" > /dev/null
wait_until 180 vm "$first" true 2>/dev/null
say $? "$dom is running again and answers over ssh"

# 5. The load balancer takes it back (after its 10 s of leaving a failed server alone).
wait_until 90 every_web_answers
say $? "lb: both web servers answer again"

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
