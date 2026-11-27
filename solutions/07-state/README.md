# Solution: the unit 7 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: move the state to a new key in the same bucket, `practice/terraform.tfstate`:
`backend.tf` with the new key.

Copy the files over yours with `cp`, in your own working folder, with `LAB=~/infrastructure-as-code-fundamentals-labs/labs/07-state`:

```sh
cp $LAB/../../solutions/07-state/backend.tf backend.tf
```

Then `source store/.env` and `tofu init -migrate-state` (type yes). The rest of the task
(shut down web-2, find the drift with a plan, repair it) is commands, not files.

Stuck for 15 minutes? Open `HINTS.md` hint 1 (or run `./check.sh --hint 1`), one hint at a
time. `wrong/` holds two wrong answers the lab's own tests use to prove that `check.sh`
can fail: you do not need them.

The lock part of the task is two terminals, both after `source store/.env`. Terminal 1:
`tofu apply` (stop at the prompt, do not answer). Terminal 2: `tofu plan 2>&1 | tee lock.txt`
(refused: it names the lock). Then answer `yes` in terminal 1.
