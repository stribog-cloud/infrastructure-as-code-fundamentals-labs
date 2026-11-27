# Solution: the unit 5 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: a fleet of three VMs, `app-1` to `app-3`, through the variable only, and a
validation rule that refuses a fourth.

Copy the files over yours with `cp`, from the lab folder `labs/05-many-machines/`:

```sh
cp ../../solutions/05-many-machines/fleet.auto.tfvars fleet.auto.tfvars
cp ../../solutions/05-many-machines/variables.tf variables.tf
```

Then `tofu apply`, make a new inventory, and run the playbook.
