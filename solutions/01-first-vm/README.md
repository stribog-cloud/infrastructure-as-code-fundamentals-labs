# Worked solution: the unit 1 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: the VM's memory is 1536 MiB (set in `variables.tf`), and a new output
`vm_memory_mib` shows it. Stuck? `HINTS.md` has three hints, one at a time.

Copy the two files over yours with `cp`, from your lab folder (the path is the top
folder of this repo):

```sh
S=~/iac-labs/solutions/01-first-vm
cp $S/variables.tf $S/outputs.tf .
tofu apply                                    # type yes: one change, in place
./check.sh                                    # RESULT: PASS
```
