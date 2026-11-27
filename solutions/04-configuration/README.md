# Solution: the unit 4 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: a second role, `ncdu`, that installs the package and puts `/etc/ncdu.conf` on
both VMs with the VM's own name in it, added to `ansible/site.yml`.

Copy the files over yours with `cp`, from the lab folder `labs/04-configuration/`:

```sh
cp -r ../../solutions/04-configuration/ansible/roles/ncdu ansible/roles/
cp ../../solutions/04-configuration/ansible/site.yml ansible/site.yml
```

Run the playbook twice from the `ansible` folder: the second run must report
`changed=0`.
