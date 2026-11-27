# Worked solution: the unit 5 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: a fleet of three VMs, `app-1` to `app-3`, through the variable only; a
limit of three names; and a second rule, a `validation` block on the variable
`memory_mib`, that refuses a value outside 512 to 4096.
Stuck? `HINTS.md` has three hints, one at a time (`./check.sh --hint 1` prints the
first). Note that `fleet.auto.tfvars` wins over the default in `variables.tf`.

Copy the two files over yours with `cp`, from your lab folder (the path is the top
folder of this repo):

```sh
S=~/iac-labs/solutions/05-many-machines
cp $S/fleet.auto.tfvars $S/variables.tf .
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)
./check.sh                                    # RESULT: PASS
```

`wrong/` holds two answers that look right and are not: each one is a patch (`patch -p1
< wrong/NAME.patch`) and a `.expect` file with the checks that must FAIL when it is
applied. They are for the repo's own tests (`tests/check-negative.sh`).
