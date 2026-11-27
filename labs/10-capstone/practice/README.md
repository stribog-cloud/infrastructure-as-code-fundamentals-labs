# The practice task: the report machine

The start set of episode 42 is a half-written solution: copy it into your own folder
and fill the gaps.

```sh
LAB=~/infrastructure-as-code-fundamentals-labs/labs/10-capstone
cd ~/capstone                                 # your own folder, with the stack applied
cp -r $LAB/episodes/ep42/start/. .
```

Six files change. Each gap is a line `# TYPE HERE (n): what to type`: type the lines in
its place and delete the marker line. The ready-made `outputs.tf` already reads the
report machine's address and passes it to the inventory.

| File | Gaps |
|---|---|
| `main.tf` | the `module "report"` call: back network only, 1024 MiB |
| `ansible/roles/report/tasks/main.yml` | the `~/.pgpass` file; the script `db-report` |
| `inventory.tftpl` | the group `reporting` (not named like the host) |
| `ansible/site.yml` | the play for `reporting`, after the database play |
| `ansible/roles/db/templates/pg_hba.conf.j2` | the loop also covers `reporting` |

Then: `source store/.env`, `tofu init` (a new module call needs it), `tofu apply`
(`Plan: 5 to add`), `tofu output -raw ansible_inventory > ansible/inventory.ini`, the
playbook twice, and `./check.sh`. Stuck for 15 minutes: `./check.sh --hint 1`.
A worked solution is in `solutions/10-capstone/` at the top of this repo: try the
task first.
