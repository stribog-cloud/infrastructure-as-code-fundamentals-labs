# Solution: the unit 10 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: add a `report` machine on the back network from the VM module, with its own
role and a `pg_hba.conf` line, and get `./check.sh` to print `RESULT: PASS` while the load
balancer is still refused by the database.

`practice/report-skeleton/` in the lab folder is the half-written version you complete.
This folder holds the finished files in `done/` (only the files you change or add) and the
lines for each gap in `answers/`. Copy the finished files over yours, from the lab folder
`labs/10-capstone/`:

```sh
cp -r ../../solutions/10-capstone/done/. .
```

Then `source store/.env`, `tofu apply` (`Plan: 5 to add`), write the inventory again
(`tofu output -raw ansible_inventory > ansible/inventory.ini`), run the playbook twice (the
second run changes nothing), and `./check.sh`.

Stuck for 15 minutes? Open `HINTS.md` hint 1 (or run `./check.sh --hint 1`), one hint at a
time. `wrong/` holds two wrong answers the lab's own tests use to prove that `check.sh`
can fail: you do not need them.
