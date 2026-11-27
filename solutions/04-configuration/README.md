# Worked solution: the unit 4 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: a second role, `ncdu`, that installs the package and puts `/etc/ncdu.conf` on
both VMs with the VM's own name in it, added to `ansible/site.yml`. Stuck? `HINTS.md`
has three hints, one at a time.

Copy the files over yours with `cp`, from your lab folder (the path is the top folder
of this repo):

```sh
S=~/infrastructure-as-code-fundamentals-labs/solutions/04-configuration
cp -r $S/ansible/roles/ncdu ansible/roles/
cp $S/ansible/site.yml ansible/site.yml
```

Run the playbook twice from the `ansible` folder: the first run changes 2 things on
each VM, the second must report `changed=0`. Then `./check.sh`.

`ncdu-answers/` holds the typed lines of the half-written role in
`practice/ncdu-skeleton/` (the repo's own test `tests/skeleton.sh` fills the gaps with
them and compares the result with `ansible/roles/ncdu`). `wrong/` holds two answers
that look right and are not: each one is a patch (`patch -p1 < wrong/NAME.patch`) and
a `.expect` file with the checks that must FAIL when it is applied. They are for the
repo's own tests (`tests/check-negative.sh`).
