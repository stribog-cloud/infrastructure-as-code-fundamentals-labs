# Solution: the unit 10 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: a third web server through the variable only: `web-3` added to `web` in
`variables.tf`.

Copy the files over yours with `cp`, from the lab folder `labs/10-capstone/`:

```sh
cp ../../solutions/10-capstone/variables.tf variables.tf
```

Then `tofu apply`, write the inventory again, and run the playbook again. The load
balancer and `pg_hba.conf` are written from the inventory, so both take in `web-3`.
