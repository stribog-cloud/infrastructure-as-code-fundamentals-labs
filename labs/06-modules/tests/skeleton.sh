#!/usr/bin/env bash
# Usage: tests/skeleton.sh [--static] [epNN ...]   Run in a lab folder on a machine with
# libvirt (plan reads the host, builds nothing). --static runs (a), (b) and the final-state
# check only (no tofu, no libvirt, no packer). For every episode in episodes/ it checks that the
# episode's start set is a sound skeleton and that the answers finish it:
#   (a) the start set plus the answers equals the finished set (done), byte for byte;
#   (b) the typed lines (answers, not blank, not comments; "#cloud-config" counts) are at
#       most 25 and at most the outline's number plus 2 (OUTLINE_TYPED in episode.cfg);
#   (c) start and done pass tofu fmt -check; done passes tofu init and tofu validate and,
#       where episode.cfg names PLAN_LINE, tofu plan prints exactly that line;
#   (d) with the gaps left empty, tofu validate fails or the episode's own check
#       (EMPTY_CHECK in episode.cfg) fails: the gaps are not decoration.
# It also checks that the done files equal the lab folder's files, unless a later
# episode finishes the same file (FOLDER_AS in episode.cfg maps a done file to the name it
# has in the folder, for example moved.tf=moved.tf.example; FOLDER_SKIP lists done files
# the folder does not hold in that state; START_DIR, ANSWERS_DIR and DONE_DIR name other
# places for the three sets, from the lab folder).
# Works on throwaway copies under /tmp, removed on exit. Prints PASS or FAIL per check.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
static=0; if [ "${1:-}" = "--static" ]; then static=1; shift; fi
export TF_CLI_ARGS="-no-color" TF_IN_AUTOMATION=1
tmp=$(mktemp -d /tmp/skeleton.XXXXXX); trap 'rm -rf "$tmp"' EXIT
export TF_PLUGIN_CACHE_DIR=$tmp/plugin-cache     # one download, shared by every init below
mkdir -p "$TF_PLUGIN_CACHE_DIR"
fail=0
say() { # say <ok:0|1> <label>
  if [ "$1" -eq 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; fail=1; fi
}

# A copy of the lab folder, with an episode's files laid over it (what cp -r does).
work() { # work <dir> <set dir>
  mkdir -p "$1"
  tar -C "$unit" --exclude=./.terraform --exclude='./terraform.tfstate*' \
    --exclude=./episodes --exclude='./lab_key*' --exclude=./store/.env \
    -cf - . | tar -C "$1" -xf -
  cp -r "$2"/. "$1"/
  ssh-keygen -q -t ed25519 -N '' -f "$1/lab_key" >/dev/null
}
typed_lines() { # typed_lines <answers dir>: non-blank, non-comment lines in the answers
  find "$1" -name '*.fill' -print0 2>/dev/null | xargs -0 -r cat |
    grep -vE '^[[:space:]]*$|^@@$|^[[:space:]]*(<!--|#)' | wc -l
  find "$1" -name '*.fill' -print0 2>/dev/null | xargs -0 -r cat |
    grep -c '^#cloud-config$' || true
}

for epdir in "$unit"/episodes/ep*/; do
  ep=$(basename "$epdir")
  [ $# -eq 0 ] || [[ " $* " == *" $ep "* ]] || continue
  OUTLINE_TYPED=0 PLAN_LINE="" TOFU_DIR="." PLAN_DROP_BACKEND="" EMPTY_CHECK="" FOLDER_AS="" FOLDER_SKIP="" DONE_CHECK="" PACKER_DIR="" START_DIR="" ANSWERS_DIR="" DONE_DIR=""
  # shellcheck disable=SC1091
  source "$epdir/episode.cfg"
  # Where the sets are: episodes/epNN/{start,answers,done}, unless episode.cfg names others
  # (paths from the lab folder: the practice skeleton and the shipped solution).
  S=$epdir/start A=$epdir/answers D=$epdir/done
  [ -z "$START_DIR" ] || S=$unit/$START_DIR
  [ -z "$ANSWERS_DIR" ] || A=$unit/$ANSWERS_DIR
  [ -z "$DONE_DIR" ] || D=$unit/$DONE_DIR
  export ANSWERS_DIR=$A
  echo "== $ep"

  # (a)
  a="$tmp/$ep-a"; mkdir -p "$a"; cp -r "$S"/. "$a"/
  "$unit/tests/fill.sh" "$epdir" "$a"
  say $? "$ep: the answers fit the gaps"
  diff -r "$a" "$D" >/dev/null
  say $? "$ep: start plus answers equals done, byte for byte"

  # (b)
  read -r n c < <(typed_lines "$A" | paste -sd' ' -)
  n=$(( n + ${c:-0} ))
  [ "$n" -le 25 ] && [ "$n" -le $(( OUTLINE_TYPED + 2 )) ]
  say $? "$ep: $n typed lines (at most 25 and at most $OUTLINE_TYPED + 2)"
  # the final-state check below needs these, so they are recorded before --static stops
  eps="${eps:-} $ep"
  echo "$ep|$FOLDER_AS" >> "$tmp/folder_as"
  echo "$ep|$FOLDER_SKIP" >> "$tmp/folder_skip"
  echo "$ep|$D" >> "$tmp/folder_done"
  [ "$static" = 1 ] && continue

  # (c)
  s="$tmp/$ep-start"; d="$tmp/$ep-done"; e="$tmp/$ep-empty"
  work "$s" "$S"; work "$d" "$D"; work "$e" "$S"
  # the empty set keeps its markers (comments) but not the hint lines, which name the values
  grep -rlE 'TYPE HERE \(' "$e" 2>/dev/null | xargs -r sed -i -E \
    '/^[[:space:]]*(#|<!--|\/\/)[[:space:]]*(shape|names|values|text|hint):/d'
  (cd "$s" && tofu fmt -check -recursive >/dev/null)
  say $? "$ep: start passes tofu fmt -check"
  (cd "$d" && tofu fmt -check -recursive >/dev/null)
  say $? "$ep: done passes tofu fmt -check"
  if [ "$TOFU_DIR" != "-" ] && [ -d "$d/$TOFU_DIR" ] && ls "$d/$TOFU_DIR"/*.tf >/dev/null 2>&1; then
    (cd "$d/$TOFU_DIR" && tofu init -backend=false -input=false >"$tmp/init.txt" 2>&1)
    say $? "$ep: done passes tofu init"
    (cd "$d/$TOFU_DIR" && tofu validate >"$tmp/val.txt" 2>&1)
    say $? "$ep: done passes tofu validate"
    if [ -n "$PLAN_LINE" ]; then
      pdir="$tmp/$ep-plan"; cp -r "$d" "$pdir"
      [ -z "$PLAN_DROP_BACKEND" ] || rm -f "$pdir/$TOFU_DIR/backend.tf"
      (cd "$pdir/$TOFU_DIR" && tofu init -input=false >/dev/null 2>&1 &&
        tofu plan -input=false -lock=false 2>&1 | grep -x "$PLAN_LINE" >/dev/null)
      say $? "$ep: tofu plan prints exactly: $PLAN_LINE"
    fi
    if [ -n "$DONE_CHECK" ]; then
      (cd "$d" && bash -c "$DONE_CHECK" >"$tmp/done.txt" 2>&1)
      say $? "$ep: the episode's own test passes on done"
    fi
    # (d)
    if [ ! -d "$A" ] || [ -z "$(ls -A "$A" 2>/dev/null)" ]; then
      echo "PASS  $ep: ready-made files only, no gaps"
    else
    (cd "$e/$TOFU_DIR" && tofu init -backend=false -input=false >/dev/null 2>&1 &&
      tofu validate >/dev/null 2>&1)
    v=$?
    c=1
    if [ -n "$EMPTY_CHECK" ]; then (cd "$e" && bash -c "$EMPTY_CHECK" >/dev/null 2>&1); c=$?; fi
    if [ -n "$EMPTY_CHECK" ]; then (cd "$d" && bash -c "$EMPTY_CHECK" >/dev/null 2>&1) || c=0; fi
    [ "$v" -ne 0 ] || [ "$c" -ne 0 ]
    say $? "$ep: with the gaps empty, validate or the episode check fails"
    fi
  else
    # Episodes with no OpenTofu root (a Packer or Ansible set): the episode check decides.
    if [ -n "$EMPTY_CHECK" ]; then
      (cd "$d" && bash -c "$EMPTY_CHECK" >/dev/null 2>&1); say $? "$ep: the episode check passes on done"
      (cd "$e" && bash -c "$EMPTY_CHECK" >/dev/null 2>&1); [ $? -ne 0 ]
      say $? "$ep: with the gaps empty, the episode check fails"
    fi
  fi
  # A Packer template (PACKER_DIR in episode.cfg): fmt, init and validate with a throwaway
  # build key; with the gaps empty, validate or the episode check must fail.
  if [ -n "$PACKER_DIR" ]; then
    for w in "$s" "$d" "$e"; do
      ssh-keygen -q -t ed25519 -N '' -f "$w/$PACKER_DIR/build_key" >/dev/null
    done
    (cd "$d/$PACKER_DIR" && packer fmt -check -diff . >/dev/null)
    say $? "$ep: done passes packer fmt -check"
    (cd "$d/$PACKER_DIR" && packer init . >/dev/null 2>&1 &&
      packer validate -var version=check . >/dev/null 2>&1)
    say $? "$ep: done passes packer init and packer validate"
    (cd "$e/$PACKER_DIR" && packer validate -var version=check . >/dev/null 2>&1)
    v=$?
    c=1
    if [ -n "$EMPTY_CHECK" ]; then (cd "$e" && bash -c "$EMPTY_CHECK" >/dev/null 2>&1); c=$?; fi
    [ "$v" -ne 0 ] || [ "$c" -ne 0 ]
    say $? "$ep: with the gaps empty, packer validate or the episode check fails"
  fi
done

# The folder is the proven final state: every done file equals the folder's file, unless a
# later episode finishes the same file, or FOLDER_SKIP names it (a state that is undone
# again, or a practice solution: the folder is the state before the practice).
if [ $# -eq 0 ]; then
  ok=0
  for ep in $eps; do
    as=$(sed -n "s/^$ep|//p" "$tmp/folder_as")
    skip=$(sed -n "s/^$ep|//p" "$tmp/folder_skip")
    dd=$(sed -n "s/^$ep|//p" "$tmp/folder_done")
    while IFS= read -r rel; do
      case " $skip " in *" $rel "*|*" all "*) continue;; esac
      later=0; seen=0
      for e2 in $eps; do
        [ "$e2" = "$ep" ] && { seen=1; continue; }
        d2=$(sed -n "s/^$e2|//p" "$tmp/folder_done")
        [ "$seen" -eq 1 ] && [ -e "$d2/$rel" ] && later=1
      done
      [ "$later" -eq 0 ] || continue
      mapped=$rel
      for pair in $as; do [ "${pair%%=*}" = "$rel" ] && mapped=${pair#*=}; done
      cmp -s "$dd/$rel" "$unit/$mapped" ||
        { echo "      differs from the folder: $ep/$rel"; ok=1; }
    done < <(cd "$dd" && find . -type f | sed 's|^\./||')
  done
  say $ok "the done files equal the lab folder's files"
fi

# before/ is unit 5's code, applied first in the learner's folder; episode 25's start set
# is then copied over it. Its root .tf files are the same flat code (so the copy changes
# nothing there), and before/ holds no module block (the module call comes in episode 26).
if [ -d "$unit/before" ]; then
  ok=0
  for f in "$unit"/before/*.tf; do
    cmp -s "$f" "$unit/episodes/ep25/start/$(basename "$f")" ||
      { echo "      before/$(basename "$f") differs from episode 25's start set"; ok=1; }
  done
  ! grep -q '^module ' "$unit"/before/*.tf || { echo "      before/ has a module block"; ok=1; }
  say $ok "before/ (unit 5's code) equals the flat root files of episode 25's start set"
  if [ "$static" = 0 ]; then
    b="$tmp/before"; work "$b" "$unit/before"
    (cd "$b" && tofu fmt -check -recursive > /dev/null && tofu init -backend=false -input=false \
      > /dev/null 2>&1 && tofu validate > /dev/null 2>&1)
    say $? "before/ passes tofu fmt -check, init and validate"
  fi
fi

# Every gap carries a hint (the names and values a beginner cannot guess) and holds values
# only: the block header, the nesting and the closing brace stay in the start set.
gh=$(python3 -I "$unit/../../tests/gap-hints.py" "$unit" 2>&1)
r=$?; [ $r -eq 0 ] || echo "$gh" | sed 's/^/      /'
say $r "every gap has a hint and keeps the block frame"

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
