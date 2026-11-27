# Worked solution: the unit 1 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: the VM's memory is 1536 MiB (set in `variables.tf`), and a new output
`vm_memory_mib` shows it. Stuck? `HINTS.md` has three hints, one at a time.

Copy the two files over yours with `cp`, from your lab folder (the path is the top
folder of this repo):

```sh
S=~/infrastructure-as-code-fundamentals-labs/solutions/01-first-vm
cp $S/variables.tf $S/outputs.tf .
tofu apply                                    # type yes: one change, in place
./check.sh                                    # RESULT: PASS
```

`wrong/` holds two answers that look right and are not: each one is a patch (`patch -p1
< wrong/NAME.patch`) and a `.expect` file with the checks that must FAIL when it is
applied. They are for the repo's own tests (`tests/check-negative.sh`).
