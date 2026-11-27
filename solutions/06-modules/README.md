# Solution: the unit 6 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: one more machine, `jump`, from the module, with 2048 MiB of memory, and a
module output `hostname` that the root module prints as `jump_hostname`.

Copy the files over yours with `cp`, in your own working folder, with `LAB=~/infrastructure-as-code-fundamentals-labs/labs/06-modules`:

```sh
S=$LAB/../../solutions/06-modules
cp $S/main.tf main.tf
cp $S/outputs.tf outputs.tf
cp $S/modules/vm/outputs.tf modules/vm/outputs.tf
```

A new module call needs `tofu init` first. Then `tofu plan` and `tofu apply`.

Stuck for 15 minutes? Open `HINTS.md` hint 1 (or run `./check.sh --hint 1`), one hint at a
time. `wrong/` holds two wrong answers the lab's own tests use to prove that `check.sh`
can fail: you do not need them.
