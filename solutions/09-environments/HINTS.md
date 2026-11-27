# Hints: the unit 9 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants dev with two web servers, a dev test that says two, one more
test run that limits the number of web servers and can fail, and prod untouched.

## Hint 2
Settings: envs/dev/dev.auto.tfvars; tests: envs/dev/tests/dev.tftest.hcl; a new
run copies the shape of the others and asserts on output.settings.

## Hint 3
A run has the shape of the others: command = plan and an assert block. The
condition compares how many web servers output.settings lists with a number, and
the error_message says what is wrong.
