# Solution: the unit 9 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: QA needs a second web server in dev: `web-2` in `envs/dev/dev.auto.tfvars`,
and the dev test changed to say two.

Copy the files over yours with `cp`, from your own folder (the one you work in):

```sh
LAB=~/infrastructure-as-code-fundamentals-labs/labs/09-environments
SOL=$LAB/../../solutions/09-environments
cp $SOL/envs/dev/dev.auto.tfvars envs/dev/dev.auto.tfvars
cp $SOL/envs/dev/tests/dev.tftest.hcl envs/dev/tests/dev.tftest.hcl
```

Try the test with only the first file copied: it fails, and that is the test doing its
job. Then copy the second, run `tofu -chdir=envs/dev test`, and apply dev. Prod must not
change.

The solution also adds a run `dev_subnet_starts_with_10_20_9` to the test: `check.sh` copies
dev to `/tmp`, changes the subnet there and requires `tofu test` to fail, so a run that
always passes (`condition = true`) does not count.

Stuck for 15 minutes? Open `HINTS.md` hint 1 (or run `./check.sh --hint 1`), one hint at a
time. `wrong/` holds two wrong answers the lab's own tests use to prove that `check.sh`
can fail: you do not need them.
