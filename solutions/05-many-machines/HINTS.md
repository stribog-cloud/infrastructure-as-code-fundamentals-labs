# Hints: unit 5 practice (three app machines and a rule for their names)

Try for 15 minutes before you open hint 1, and wait again before the next one.
./check.sh --hint 1 (or 2, 3) prints the same text.

## Hint 1

The check wants three machines named app-1 to app-3, a limit of three, and a rule
that refuses a fleet of one.

## Hint 2

The web variable in variables.tf already has one validation block; the new rule is
a second block in the same variable.

## Hint 3

The second block has the shape of the first: a condition that compares
length(var.web) with a number, and an error_message that says what is wrong.
