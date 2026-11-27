#!/usr/bin/env bash
# Usage: tests/check-negative.sh   Proves that check.sh tells right from wrong. Run
# it in an applied lab (VMs up, ansible/inventory.ini made, the nginx role run) that
# has NOT been changed by the practice task. It runs:
#   1. the untouched lab: check.sh must exit 1, and exactly the labels listed in
#      solutions/04-configuration/wrong/untouched.expect must FAIL;
#   2. each wrong solution (solutions/04-configuration/wrong/NAME.patch, applied with
#      patch -p1, then the playbook): exactly the labels in NAME.expect must FAIL;
#      the patch is then reverted and ncdu taken off the VMs again;
#   3. the shipped solution: check.sh must exit 0 with no FAIL line.
# Every FAIL must be followed by a "hint:" line, and ./check.sh --hint 1..3 must print
# the text of HINTS.md. It leaves the lab as it found it. The output shows every
# check.sh run, FAIL and PASS lines both. This one changes the VMs.
set -uo pipefail
cd "$(dirname "$0")/.."
sol=../../solutions/04-configuration
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }
backup=$(mktemp -d /tmp/check-negative.XXXXXX); trap 'rm -rf "$backup"' EXIT
cp ansible/site.yml "$backup"/site.yml

# "apply" here is the playbook; "reset" takes ncdu off both VMs again (a wrong
# solution that ran must not leave its work behind). Needs ansible/inventory.ini.
apply() { (cd ansible && ansible-playbook -i inventory.ini site.yml 2>&1 | tail -n 4); }
reset() {
  (cd ansible && ansible web -i inventory.ini -b -m ansible.builtin.apt \
    -a "name=ncdu state=absent purge=true" > /dev/null 2>&1
   ansible web -i inventory.ini -b -m ansible.builtin.file \
    -a "path=/etc/ncdu.conf state=absent" > /dev/null 2>&1)
}
# run_check <title> <expected-FAIL-labels-file|none>
run_check() {
  local title=$1 expect=$2 out rc got want
  echo "=== $title"
  out=$(./check.sh 2>&1); rc=$?
  echo "$out"
  got=$(echo "$out" | sed -n 's/^FAIL  //p' | sort)
  if [ "$expect" = none ]; then
    [ "$rc" -eq 0 ] && [ -z "$got" ] && ok "$title: RESULT PASS, no FAIL" ||
      bad "$title: expected PASS (exit $rc)"
  else
    want=$(sort "$expect")
    [ "$rc" -eq 1 ] && ok "$title: exit 1" || bad "$title: exit $rc, expected 1"
    if [ "$got" = "$want" ]; then ok "$title: exactly the listed checks FAIL"
    else bad "$title: FAIL set differs"; echo "--- wanted"; echo "$want"
      echo "--- got"; echo "$got"; fi
    # every FAIL line is followed by a hint line
    [ "$(echo "$out" | grep -c '^FAIL  ')" = "$(echo "$out" | grep -c '^hint: ')" ] &&
      ok "$title: a hint under every FAIL" || bad "$title: a FAIL has no hint line"
  fi
}

run_check "untouched lab" "$sol/wrong/untouched.expect"
for p in "$sol"/wrong/*.patch; do
  name=$(basename "$p" .patch)
  echo "=== apply wrong solution $name"
  patch -s -p1 < "$p" || { bad "$name: patch does not apply"; continue; }
  args=""; [ -f "$sol/wrong/$name.args" ] && args=$(cat "$sol/wrong/$name.args")
  # shellcheck disable=SC2086
  apply $args
  run_check "wrong solution $name" "$sol/wrong/$name.expect"
  patch -s -R -p1 < "$p"; rm -rf ansible/roles/ncdu; reset
done
echo "=== apply the shipped solution"
cp -r "$sol"/ansible/roles/ncdu ansible/roles/
cp "$sol"/ansible/site.yml ansible/site.yml
apply
run_check "shipped solution" none
rm -rf ansible/roles/ncdu; cp "$backup"/site.yml ansible/site.yml; reset

# the hints: check.sh --hint N prints the N-th hint of HINTS.md
for n in 1 2 3; do
  want=$(awk -v n="$n" '$0 == "## Hint " n {f=1; next} /^## / {f=0}
    f && NF {printf "%s ", $0}' "$sol/HINTS.md" | sed 's/ *$//')
  got=$(./check.sh --hint "$n" | sed 's/^hint [0-9]: //' | tr '\n' ' ' |
    sed 's/ *$//')
  [ "$got" = "$want" ] && ok "hint $n matches HINTS.md" ||
    bad "hint $n differs from HINTS.md"
done
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
