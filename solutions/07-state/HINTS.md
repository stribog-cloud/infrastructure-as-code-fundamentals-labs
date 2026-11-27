# Hints: the unit 7 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants the state under a new key, web-2 repaired, and a saved refusal
that names the new key.

## Hint 2
Change key in backend.tf and run tofu init -migrate-state; hold the repair apply
at its prompt in one terminal; save the refused plan's output with tee.

## Hint 3
Terminal 2: source store/.env, then tofu plan 2>&1 | tee lock.txt; answer yes in
terminal 1 afterwards.
