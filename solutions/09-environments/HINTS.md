# Hints: the unit 9 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants dev with two web servers, a dev test that says two, one more
test run that can fail, and prod untouched.

## Hint 2
Settings: envs/dev/dev.auto.tfvars; tests: envs/dev/tests/dev.tftest.hcl; a new
run copies the shape of the others and asserts on output.settings.

## Hint 3
assert { condition = startswith(output.settings.subnet, "10.20.9.")
error_message = "dev must use 10.20.9.x" }
