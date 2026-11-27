# The practice task: the report machine

The start set of episode 49 is a half-written solution: copy it into your own folder
and fill the gaps.

```sh
LAB=~/iac-labs/labs/10-capstone
cd ~/capstone                                 # your own folder, with the stack applied
cp -r $LAB/episodes/ep49/start/. .
```

The goal: a fifth machine, `report`, on the back network only (1024 MiB), that can read
the database with `psql` while the load balancer is still refused. Each gap is a line
`# TYPE HERE (n): what to type`: find them (`grep -rn "TYPE HERE" .`), type the lines in
their place and delete the marker lines. The ready-made `outputs.tf` already reads the
report machine's address and passes it to the inventory.

Then: `source store/.env`, `tofu init` (a new module call needs it), `tofu apply`
(`Plan: 5 to add`), `tofu output -raw ansible_inventory > ansible/inventory.ini`, the
playbook twice, and `./check.sh`. Stuck for 15 minutes: `./check.sh --hint 1`.
A worked solution is in `solutions/10-capstone/` at the top of this repo: try the
task first.
