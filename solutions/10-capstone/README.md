# Solution: the unit 10 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: add a `report` machine on the back network from the VM module, with its own
role and a `pg_hba.conf` line, and get `./check.sh` to print `RESULT: PASS` while the load
balancer is still refused by the database.

The start set of episode 42 (`$LAB/episodes/ep42/start`) is the half-written version you
complete. This folder holds the lines for each gap in `answers/` and the finished folder
in `done/` (the same files as the start set, with the gaps filled). Copy the finished
files over yours, from your own folder (`LAB=~/infrastructure-as-code-fundamentals-labs/labs/10-capstone`):

```sh
cp -r $LAB/../../solutions/10-capstone/done/. .
```

Then `source store/.env`, `tofu init` (a new module call needs it), `tofu apply` (`Plan: 5
to add`), write the inventory again (`tofu output -raw ansible_inventory >
ansible/inventory.ini`), run the playbook twice (the second run changes nothing), and
`./check.sh`.

Stuck for 15 minutes? Open `HINTS.md` hint 1 (or run `./check.sh --hint 1`), one hint at a
time. `wrong/` holds two wrong answers the lab's own tests use to prove that `check.sh`
can fail: you do not need them.
