#!/usr/bin/env bash
# Usage: tests/skeleton.sh [--static]   Proves the episode start sets of this unit.
# For every folder episodes/epNN/ (start, answers, done, spec.env):
#   (a) the start set with every gap filled from answers/<file>.fill equals done, byte
#       for byte; every gap marker's number equals the lines of its answer;
#   (b) the typed lines (non-blank, non-comment lines in the answers; the #cloud-config
#       line counts) are at most 25 and at most TYPED_OUTLINE + 2 (from spec.env);
#   (c) done passes tofu init, validate and fmt -check, and tofu plan prints exactly
#       PLAN_LINE (spec.env, when set); start passes tofu fmt -check;
#   (d) a start set with the gaps left empty (the marker lines deleted) fails tofu
#       validate or GAP_CHECK (spec.env: a command that succeeds on a finished set).
# The last done set must equal the unit folder (the proven final state).
# --static runs (a), (b) and the final-state check only (no tofu, no libvirt).
# Works on throwaway copies under /tmp, removed on exit. Run it from anywhere.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
static=0; [ "${1:-}" = "--static" ] && static=1
work=$(mktemp -d /tmp/skeleton.XXXXXX); trap 'rm -rf "$work"' EXIT
fail=0
ok()  { echo "PASS  $*"; }
bad() { echo "FAIL  $*"; fail=1; }

# fill <startdir> <answersdir> <outdir>: copy start to out, put the answers in the gaps
fill() {
  python3 - "$1" "$2" "$3" <<'PY'
import os, re, shutil, sys
start, ans, out = sys.argv[1:]
shutil.copytree(start, out, dirs_exist_ok=True)
mk = re.compile(r"^\s*(?:# |<!-- )TYPE HERE \((\d+)\):.*$")
hint = re.compile(r"^\s*(?:#|<!--|//)\s*(?:shape|names|values|text|hint):")
rc = 0
for dp, _, fs in os.walk(ans):
    for f in fs:
        rel = os.path.relpath(os.path.join(dp, f), ans)[: -len(".fill")]
        segs, cur = [], None
        for line in open(os.path.join(dp, f)).read().split("\n")[:-1]:
            if line.startswith("#-- gap"):
                cur = []; segs.append(cur)
            else:
                cur.append(line)
        lines = open(os.path.join(start, rel)).read().split("\n")
        res, k, inhint = [], 0, False
        for line in lines:
            m = mk.match(line)
            if inhint and hint.match(line):
                continue  # the hint lines under a marker go with it
            inhint = bool(m)
            if m:
                seg = segs[k]; k += 1
                n = len([l for l in seg if l.strip()])
                if n != int(m.group(1)):
                    print(f"marker says {m.group(1)}, answer has {n}: {rel}")
                    rc = 1
                res += seg
            else:
                res.append(line)
        if k != len(segs):
            print(f"{rel}: {len(segs)} answers, {k} gaps"); rc = 1
        open(os.path.join(out, rel), "w").write("\n".join(res))
sys.exit(rc)
PY
}
# typed_lines <answersdir>: non-blank, non-comment lines (#cloud-config counts)
typed_lines() {
  find "$1" -name '*.fill' -print0 | xargs -0 -r cat |
    grep -v -e '^#-- gap' -e '^[[:space:]]*$' -e '^[[:space:]]*# ' \
      -e '^[[:space:]]*#$' -e '^[[:space:]]*//' -e '^[[:space:]]*<!--' |
    wc -l | tr -d ' '
}
tofu_env() { export TF_PLUGIN_CACHE_DIR=$work/plugin-cache TF_IN_AUTOMATION=1
  mkdir -p "$TF_PLUGIN_CACHE_DIR"; }
# prep <dir>: a throwaway key file next to the files, as the lab expects
prep() {
  # LAB SHORTCUT: no passphrase on a throwaway key; real keys keep one.
  [ -f "$unit/lab_key.pub" ] && cp "$unit/lab_key.pub" "$1/" ||
    ssh-keygen -q -t ed25519 -N '' -C skeleton -f "$1/lab_key"
}

eps=$(cd "$unit/episodes" && ls -d ep* 2>/dev/null)
[ -n "$eps" ] || { bad "no episodes/ folders"; exit 1; }
last=""
for ep in $eps; do
  e="$unit/episodes/$ep"; last=$ep
  TYPED_OUTLINE=""; PLAN_LINE=""; GAP_CHECK=""; FMT_SKIP_START=""
  [ -f "$e/spec.env" ] && source "$e/spec.env"
  # (a) skeleton plus answers equals done
  rm -rf "$work/filled"
  if [ -d "$e/answers" ]; then
    if msg=$(fill "$e/start" "$e/answers" "$work/filled" 2>&1) &&
       diff -r "$work/filled" "$e/done" > "$work/diff.txt"; then
      ok "$ep: skeleton plus answers equals done"
    else bad "$ep: skeleton plus answers differs from done"
      echo "      $msg"; head -n 5 "$work/diff.txt" | sed 's/^/      /'; fi
    # (b) typed lines
    n=$(typed_lines "$e/answers"); cap=25
    if [ -n "$TYPED_OUTLINE" ] && [ $((TYPED_OUTLINE + 2)) -lt $cap ]; then
      cap=$((TYPED_OUTLINE + 2)); fi
    if [ "$n" -le "$cap" ]; then ok "$ep: $n typed lines (limit $cap)"
    else bad "$ep: $n typed lines, limit $cap"; fi
  else
    diff -r "$e/start" "$e/done" > /dev/null && ok "$ep: no gaps, start equals done" ||
      bad "$ep: no answers folder, but start differs from done"
  fi
  [ "$static" = 1 ] && continue
  # (c) tofu on done and start
  tofu_env
  d="$work/done-$ep"; cp -r "$e/done" "$d"; prep "$d"
  if ls "$d"/*.tf > /dev/null 2>&1; then
    ( cd "$d" && tofu init -no-color > init.out 2>&1 ) && ok "$ep: done: tofu init" ||
      { bad "$ep: done: tofu init"; tail -n 3 "$d/init.out" | sed 's/^/      /'; }
    ( cd "$d" && tofu validate -no-color > val.out 2>&1 ) &&
      ok "$ep: done: tofu validate" ||
      { bad "$ep: done: tofu validate"; head -n 6 "$d/val.out" | sed 's/^/      /'; }
    ( cd "$d" && tofu fmt -check -recursive -no-color > fmt.out 2>&1 ) &&
      ok "$ep: done: tofu fmt -check" ||
      { bad "$ep: done: tofu fmt -check"; head -n 3 "$d/fmt.out" | sed 's/^/      /'; }
    if [ -n "$PLAN_LINE" ]; then
      got=$(cd "$d" && tofu plan -no-color 2>&1 | grep '^Plan:' || true)
      [ "$got" = "$PLAN_LINE" ] && ok "$ep: done: $got" ||
        { bad "$ep: done: plan line is '$got', expected '$PLAN_LINE'"; }
    fi
    s="$work/start-$ep"; cp -r "$e/start" "$s"
    # FMT_SKIP_START (spec.env): files whose skeleton cannot parse alone (a gap holds
    # the opening line of a block), so fmt cannot read them before they are filled.
    for sk in $FMT_SKIP_START; do rm -f "$s/$sk"; done
    ( cd "$s" && tofu fmt -check -recursive -no-color > fmt.out 2>&1 ) &&
      ok "$ep: start: tofu fmt -check" ||
      { bad "$ep: start: tofu fmt -check"; head -n 3 "$s/fmt.out" | sed 's/^/      /'; }
    # (d) the gaps are not decoration
    if grep -rqE '(# |<!-- )TYPE HERE \(' "$e/start"; then
      g="$work/empty-$ep"; cp -r "$e/start" "$g"; prep "$g"
      find "$g" -type f -exec sed -i -E -e '/(# |<!-- )TYPE HERE \(/d' \
        -e '/^[[:space:]]*(#|<!--|\/\/)[[:space:]]*(shape|names|values|text|hint):/d' {} +
      broken=0
      ( cd "$g" && tofu init -no-color > /dev/null 2>&1 &&
        tofu validate -no-color > val.out 2>&1 ) || broken=1
      if [ "$broken" = 0 ] && [ -n "$GAP_CHECK" ]; then
        ( cd "$g" && bash -c "$GAP_CHECK" > /dev/null 2>&1 ) || broken=1
      fi
      [ "$broken" = 1 ] && ok "$ep: start with empty gaps is refused" ||
        bad "$ep: start with empty gaps still validates (set GAP_CHECK in spec.env)"
    fi
  fi
done
# the practice skeleton (episode 22): its gaps plus the shipped answers equal the
# shipped worked solution, and the answers are a short job
sol=$unit/../../solutions/04-configuration
rm -rf "$work/prac"
if msg=$(fill "$unit/practice/ncdu-skeleton/roles/ncdu" "$sol/ncdu-answers" \
    "$work/prac" 2>&1) &&
  diff -r "$work/prac" "$sol/ansible/roles/ncdu" > "$work/diff.txt"
then ok "practice skeleton plus answers equals the shipped role"
else bad "practice skeleton plus answers differs from the shipped role"
  echo "      $msg"; head -n 5 "$work/diff.txt" | sed 's/^/      /'; fi
n=$(typed_lines "$sol/ncdu-answers")
[ "$n" -le 25 ] && ok "practice skeleton: $n typed lines (limit 25)" ||
  bad "practice skeleton: $n typed lines, limit 25"
# the last done set is the unit's proven final state
bad_files=""
while IFS= read -r f; do
  cmp -s "$unit/episodes/$last/done/$f" "$unit/$f" || bad_files="$bad_files $f"
done < <(cd "$unit/episodes/$last/done" && find . -type f | sed 's|^\./||' | sort)
[ -z "$bad_files" ] && ok "$last: done equals the unit folder" ||
  bad "$last: done differs from the unit folder:$bad_files"

# Every gap carries a hint (the names and values a beginner cannot guess) and holds values
# only: the block header, the nesting and the closing brace stay in the start set.
gh=$(python3 -I "$unit/../../tests/gap-hints.py" "$unit" 2>&1)
if [ $? -eq 0 ]; then ok "every gap has a hint and keeps the block frame"
else bad "gaps without a hint, or holding a block frame"; echo "$gh" | sed 's/^/      /'; fi

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
