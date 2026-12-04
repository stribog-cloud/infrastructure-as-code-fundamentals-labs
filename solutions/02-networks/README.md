# Worked solution: the unit 2 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: a third VM, `web-3`, on the same network as the other two, and the output
`web_3_ip`. The plan before you apply reads `Plan: 4 to add, 0 to change, 0 to
destroy.` Stuck? `HINTS.md` has three hints, one at a time.

`solution.patch` changes `main.tf` (the `web-3` block, a copy of `web-2` with the names
changed and no `mac` line) and `outputs.tf` (the output `web_3_ip`). From your lab
folder:

```sh
patch -p1 < ~/iac-labs/solutions/02-networks/solution.patch
tofu plan                                     # Plan: 4 to add, 0 to change, ...
tofu apply                                    # type yes
./check.sh                                    # RESULT: PASS
```
