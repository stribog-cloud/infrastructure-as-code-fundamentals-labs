# Hints: unit 5 practice (three app machines and a rule for their names)

Try for 15 minutes before you open hint 1, and wait again before the next one.
./check.sh --hint 1 (or 2, 3) prints the same text.

## Hint 1

The check wants three machines named app-1 to app-3, a limit of three, and a rule
that refuses a memory outside 512 to 4096.

## Hint 2

The web variable in variables.tf already has a validation block; the new rule is a
validation block of the same shape in the memory_mib variable.

## Hint 3

The second rule has the shape of the first one: a condition that compares a value
with numbers (here the variable memory_mib, in its own validation block), and an
error_message that says what is wrong.
