#!/usr/bin/env python3
"""Usage: python3 -I tests/gap-hints.py labs/NN-name   Static check of the gaps of one lab.

Every gap a learner fills must give what a beginner cannot work out alone, and must leave
the frame of the code in place. For every gap (a marker line "# TYPE HERE (n): what to
type", or "<!-- TYPE HERE (n): ... -->") it checks:

  (1) a hint follows the marker: one or more lines "# shape: ...", "# names: ...",
      "# values: ...", "# text: ..." or "# hint: ..." right under it (the exact names,
      values or the one-line shape). The fill scripts drop these lines with the marker.
  (2) the gap holds values only, never the frame (checked against the episode's answers):
      .tf/.hcl/.tfvars: no block header ("resource ... {", "terraform {", "assert {") and
      no brace or bracket that closes something opened outside the gap; .yaml/.yml: no
      top-level line (column 0) and no "#cloud-config"; .tftpl: no "[group]" line and no
      "%{ }" directive; .j2: no "{% %}" directive.

Rule (2) does not apply to a practice start set, where a learner writes a whole block
from its neighbours: an episode whose spec.env or episode.cfg sets GAP_BLOCKS_OK=1, and
the unit 4 practice skeleton. Nor to a gap named in WHOLE_BLOCK_GAPS (episode.cfg, as
"file:n"): a block that must not exist before it is typed, such as a backend (the state
stays local until then); its hint lines must then name every block header of the gap.
Rule (1) applies everywhere. Exits 1 on any failure.
"""
import pathlib
import re
import shlex
import sys

unit = pathlib.Path(sys.argv[1]).resolve()
MARK = re.compile(r"^[ \t]*(#|<!--)[ \t]*TYPE HERE \((\d+)\):")
HINT = re.compile(r"^[ \t]*(#|<!--|//)[ \t]*(shape|names|values|text|hint):")
HEADER = re.compile(r'^\s*[A-Za-z_][\w-]*(\s+("[^"]*"|[A-Za-z_][\w-]*))*\s*\{\s*$')
fails = []
checked = 0


def cfg(epdir):
    vals = {}
    for name in ("spec.env", "episode.cfg"):
        f = epdir / name
        if f.exists():
            for tok in shlex.split(f.read_text(), comments=True):
                if "=" in tok:
                    k, v = tok.split("=", 1)
                    vals[k] = v
    return vals


def segments(fill):
    lines = fill.read_text().splitlines()
    if any(l.startswith("#-- gap") for l in lines):
        segs = []
        for l in lines:
            if l.startswith("#-- gap"):
                segs.append([])
            elif segs:
                segs[-1].append(l)
        return segs
    segs = [[]]
    for l in lines:
        if l == "@@":
            segs.append([])
        else:
            segs[-1].append(l)
    return segs


def frame_problems(rel, seg):
    """The frame lines a gap holds (rule 2), as short messages."""
    name = rel.name
    code = [l for l in seg if l.strip() and not re.match(r"^\s*(#|//|<!--)", l)]
    out = []
    if name.endswith((".tf", ".hcl", ".tfvars")):
        depth = 0
        for l in code:
            s = l.strip()
            if HEADER.match(l) and "=" not in s:
                out.append(f"block header in the gap: {s}")
            bare = re.sub(r'"(\\.|[^"\\])*"', '""', s.split(" #")[0])
            for ch in bare:
                depth += ch in "{[("
                depth -= ch in "}])"
                if depth < 0:
                    out.append(f"closes a block opened outside the gap: {s}")
                    depth = 0
        if depth > 0:
            out.append("opens a block that is closed outside the gap")
    elif name.endswith((".yaml", ".yml")):
        for l in seg:
            if l.startswith("#cloud-config"):
                out.append("the #cloud-config header is in the gap")
        for l in code:
            if not l[0].isspace():
                out.append(f"top-level line in the gap: {l.strip()}")
    elif name.endswith(".tftpl"):
        for l in code:
            if l.strip().startswith("[") or "%{" in l:
                out.append(f"group line or template directive in the gap: {l.strip()}")
    elif name.endswith(".j2"):
        for l in code:
            if "{%" in l:
                out.append(f"template directive in the gap: {l.strip()}")
    return out


def check_hints(path):
    global checked
    lines = path.read_text().splitlines()
    for i, l in enumerate(lines):
        if MARK.match(l):
            checked += 1
            if i + 1 >= len(lines) or not HINT.match(lines[i + 1]):
                fails.append(f"{path.relative_to(unit)}:{i + 1}: gap with no hint line "
                             "(shape:, names:, values:, text: or hint:) under the marker")


# (1) every file of the unit that holds a gap
for p in sorted(unit.rglob("*")):
    if not p.is_file() or p.suffix == ".md" or "tests" in p.relative_to(unit).parts:
        continue
    if p.suffix == ".fill" or ".terraform" in p.parts:
        continue
    try:
        text = p.read_text()
    except UnicodeDecodeError:
        continue
    if "TYPE HERE (" in text:
        check_hints(p)

# (2) every start set against its answers
pairs = []
for ep in sorted((unit / "episodes").glob("ep*")):
    c = cfg(ep)
    start = unit / c["START_DIR"] if c.get("START_DIR") else ep / "start"
    answers = unit / c["ANSWERS_DIR"] if c.get("ANSWERS_DIR") else ep / "answers"
    whole = set(c.get("WHOLE_BLOCK_GAPS", "").split())
    pairs.append((ep.name, start, answers, c.get("GAP_BLOCKS_OK") == "1", whole))
prac = unit / "practice" / "ncdu-skeleton" / "roles" / "ncdu"
if prac.is_dir():
    pairs.append(("practice", prac,
                  unit.parent.parent / "solutions" / unit.name / "ncdu-answers", True, set()))


def hints_of(path, k):
    """The hint lines under the k-th marker of a start file, as one string."""
    lines, n = path.read_text().splitlines(), 0
    for i, l in enumerate(lines):
        if MARK.match(l):
            n += 1
            if n == k:
                out = []
                for h in lines[i + 1:]:
                    if not HINT.match(h):
                        break
                    out.append(h)
                return "\n".join(out)
    return ""


for label, start, answers, blocks_ok, whole in pairs:
    if blocks_ok or not answers.is_dir():
        continue
    for fill in sorted(answers.rglob("*.fill")):
        rel = fill.relative_to(answers).with_suffix("")
        for k, seg in enumerate(segments(fill), 1):
            if f"{rel}:{k}" in whole:
                # WHOLE_BLOCK_GAPS (episode.cfg): a block that must not exist before it is
                # typed (a backend changes where the state lives). Its hint names the frame.
                hint = hints_of(start / rel, k)
                for l in seg:
                    if HEADER.match(l) and "=" not in l:
                        head = l.strip().rstrip("{").strip()
                        if head not in hint:
                            fails.append(f"{label}/{rel} gap {k}: whole-block gap, but the "
                                         f"hint does not name its frame: {head}")
                continue
            for msg in frame_problems(rel, seg):
                fails.append(f"{label}/{rel} gap {k}: {msg}")

for f in fails:
    print(f"FAIL  {f}")
if fails:
    print(f"RESULT: FAIL ({len(fails)} gap problems, {checked} gaps)")
    sys.exit(1)
print(f"RESULT: PASS ({checked} gaps, each with a hint, none holding a block frame)")
