# Unit 10 lab: the capstone

Everything from the course in one small system: a load balancer, two web servers and a database, on two networks.

```
you (the host) --> lb 10.20.10.10 (front, NAT)
                   --> web-1, web-2 (back, isolated) --> db 10.20.110.20 (back)
```

- **lb**: nginx, on both networks. The only machine on the front network. It passes every request on to a web server,
  in turn (round-robin).
- **web-1, web-2**: nginx with a page that names the machine. Back network only.
- **db**: PostgreSQL, back network only. It listens on its back address, and `pg_hba.conf` lets in only the web servers.
- **front** (`cap-front`, `10.20.10.0/24`): NAT, as in every unit so far. **back** (`cap-back`, `10.20.110.0/24`):
  isolated. No `forward` line: the machines reach each other and the host, nothing beyond. No internet there, so every
  package comes from the golden image, and Ansible only switches on and configures.

Everything this lab creates is named `cap-*`. The state is in the store from unit 7, under the key
`unit10/terraform.tfstate`.

**Episodes, skeletons and restart points.** `episodes/ep38/`, `ep39/`, `ep40/` and `ep40b/` each hold the
episode's `start/` set (skeleton files with gaps: a gap is a line `# TYPE HERE (n): what to type` that you replace
by your own lines; the ready-made files the episode needs), `answers/` (the typed lines for every gap, in order) and
`done/` (the finished files). Start an episode with `cp -r episodes/ep38/start/. .`, type into the gaps, delete each
marker line, and compare with `diff -r episodes/ep38/done/network.tf network.tf` (only what you typed wrong shows).
Stuck at episode 38, 39, 40: copy its `start/` set again. The folder you cloned is the finished state, equal to
`episodes/ep40/done/` (episode 40b is the worked change that is undone again). `tests/skeleton.sh` proves that every
skeleton plus its answers equals `done`, and that every set passes `tofu validate` and `tofu fmt -check`.

Starts from unit 8's folder. What changed: `network.tf` has two networks, with two DHCP reservations (unit 2) for the
load balancer and the database; `modules/vm` takes a list of networks (`networks`, one card each, instead of one
`network` name; a VM on one network passes a list of one) and gives DHCP to every card (a cloud-init network config);
the module reports one address per network (`ips`); `main.tf` calls the module three times (`lb`, `web` with
`for_each`, `db`); the Packer template takes the package list as a variable and the image is version 3 (nginx and
PostgreSQL, both installed but switched off); `ansible/` has three roles, `lb`, `web` and `db`; `vm.sh` knows every
machine by name (`vm db <command>`); `check.sh` is the final assessment. The timing from unit 8 is gone.

Before you start: unit 8's setup (Ansible, `jq`, Packer, `/dev/kvm`), about 6 GiB of free memory (four VMs: 1 GiB
each for lb, web-1 and web-2, 2 GiB for db), about 15 GiB free under `/var/lib` (the image, the four disks and Packer's
output), and `10.20.10.0/24` and `10.20.110.0/24` free: `ip -4 route` must show neither.

```sh
# LAB SHORTCUT: no passphrase on the key, so scripts never stop to ask; a real key has one.
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only

# 1. The golden image, version 3: nginx and PostgreSQL (packer/variables.pkr.hcl),
#    switched off.
cd packer
# LAB SHORTCUT: no passphrase on the build key either; a real key has one.
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
packer init .
packer validate .
packer build .                                # a few minutes
sudo install -m 0644 output-3/golden-ubuntu-26.04-v3.qcow2 /var/lib/libvirt/images/
cd ..

# 2. The store and the backend. Episode 38: the networks, from its start set.
cp -r episodes/ep38/start/. .                  # type into the gaps, delete the marker lines
# Episode 39: the load balancer and the database.
cp -r episodes/ep39/start/. .                  # type into the gaps, delete the marker lines
store/start.sh
# the keys, for this terminal: nothing is printed
source store/.env
tofu init                                     # Successfully configured the backend "s3"
# 5 passed: tiers, networks, who is where, reservations
tofu test
# Plan: 22 to add (2 networks, 4 machines x 5 objects)
tofu plan

# 3. Build it, configure it. Episode 40: the roles and the integration test (ready-made).
cp -r episodes/ep40/start/. .
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini
# db, then the web servers, then lb
(cd ansible && ansible-playbook -i inventory.ini site.yml)
# again: changed=0 on every machine
(cd ansible && ansible-playbook -i inventory.ini site.yml)

# 4. Outside in.
source vm.sh
# Hello from web-1, then Hello from web-2
curl -s http://10.20.10.10; curl -s http://10.20.10.10
# (1 row): web-1 reaches the database by name
vm web-1 psql -h db -U app -d app -c 'select 1'
# refused: no pg_hba.conf entry for host ...
vm lb psql -h db -U app -d app -c 'select 1'
# nothing: the back network has no way out
vm web-1 curl -sI --max-time 5 https://cloud-images.ubuntu.com
./verify.sh                                   # RESULT: PASS
./check.sh                                    # 8 PASS and 7 FAIL (the report machine is the practice)
# The integration test: shuts web-1 down, checks the load balancer, starts it again.
./integration.sh                              # RESULT: PASS
```

The database password is made by Ansible on its first run and saved in `ansible/db_password` (in `.gitignore`); the
web servers get it in `~/.pgpass`, so `psql` asks for nothing. Never commit it, never show it.

This shows the pattern, not a production database: backups, TLS and monitoring are out of scope.

**The worked change (episode 40).** Add a third web server through the variable only: `episodes/ep40b/` has
the one line (`"web-3"` in the default of `web` in `variables.tf`). `tofu apply` (`Plan: 5 to add`). Forget the
inventory and the playbook, and web-3 is refused by the database: `vm web-3 psql -h db -U app -d app -c 'select 1'`
prints `FATAL:  no pg_hba.conf entry for host ...`. Write the inventory again and run the playbook again: the same
command prints `(1 row)`. The load balancer and `pg_hba.conf` are written from the inventory, so both take in
`web-3`. Then take `web-3` out again and apply (the practice needs at most 5 machines).

**The practice task: the report machine.** Add a fifth machine, `report`, on the back network only, from the VM
module, with its own Ansible role (it reads from the database and prints a number with `db-report`), its own
inventory group (`reporting`) and a `pg_hba.conf` line for it, while the load balancer is still refused.
`practice/report-skeleton/` is a half-written solution (see `practice/README.md`): copy it over the lab folder and fill
its gaps. `./check.sh` has the 8 checks of the final assessment and 7 for the report machine. A worked solution is in
`solutions/10-capstone/` at the top of this repo: try the task first.
Stuck for 15 minutes? Open hint 1 (`./check.sh --hint 1`, or `solutions/10-capstone/HINTS.md`), and hint 2 and then
hint 3 only if you are still stuck.

```sh
# type yes: Destroy complete! Resources: 22 destroyed (27 after the practice)
tofu destroy
# or, if something went wrong and you want a clean slate (asks for yes): ./cleanup.sh
rm ansible/inventory.ini ansible/db_password  # generated files
sudo rm /var/lib/libvirt/images/golden-ubuntu-26.04-v3.qcow2
rm -r packer/output-3                         # Packer's own copy
store/stop.sh                                 # the store stops; its data and keys stay
virsh -c qemu:///system list --all            # no cap-* VMs
virsh -c qemu:///system vol-list default      # no cap-* volumes
virsh -c qemu:///system net-list --all        # no cap-front, no cap-back
```

**Something went wrong and you want a clean slate?** `./cleanup.sh` (it asks for `yes`; or `./cleanup.sh --yes`):
destroys what OpenTofu knows (after loading `store/.env`), removes every `cap-*` object that is still left in
libvirt, removes `ansible/inventory.ini`, `ansible/db_password`, `packer/output-3` and the golden image file, and prints
the leftover check. It never touches the Ubuntu base image, your `lab_key`, or the store and its data.

**Serial console.** Every VM has one: `virsh -c qemu:///system console cap-db` shows the boot and the login prompt
(leave with `Ctrl+]`). Use it when a VM does not come up and ssh does not answer.

### Undo the course setup (when you are done with the course)

`./undo-course-setup.sh` lists what it will do and asks for `yes`; `--dry-run` only lists; `--packages` also removes
OpenTofu and Packer and their apt sources. It never removes you from the `libvirt` or `kvm` group, and never removes
QEMU or libvirt: it prints how to do those yourself.

| What the course installed | Where | Removed by |
|---|---|---|
| OpenTofu 1.13.10, Packer 1.16.3, held at those versions | apt packages `tofu`, `packer`; `apt-mark hold` | `--packages`; the hold: always |
| the OpenTofu and HashiCorp apt sources and keys | `/etc/apt/sources.list.d/`, `/etc/apt/keyrings/`, `/usr/share/keyrings/` | `--packages` |
| QEMU, libvirt, UEFI firmware, git, xorriso and the small tools | apt packages | by hand (`sudo apt remove`) |
| the `libvirt` and `kvm` groups for your user | your account | by hand (`sudo gpasswd -d $USER libvirt`) |
| the Ubuntu cloud image | `/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img` | by hand |
| Ansible and the `ansible-core` package | `pipx` | `pipx uninstall ansible-core` |
| the state store: service, package, data, keys | `versitygw`, `/srv/s3`, `store/.env` | always (`store/remove.sh`) |
| the lab's ssh keys | `lab_key`, `packer/build_key` | always |

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `cloud-init.yaml` | a password, or `sudo` limited to named commands |
| passwordless `sudo` for the Packer build user, until the build ends | `packer/seed-user-data.pkrtpl`, `packer/ubuntu.pkr.hcl` | remove the user in the same way, and never reuse its key |
| host-key checking off, host keys not kept | `vm.sh`, `inventory.tftpl` | keep checking on and keep `known_hosts` |
| a key without a passphrase | the `-N ''` option of `ssh-keygen`, above | a passphrase and an agent |
| the state store on plain `http`, no encryption, no versioning | `store/lib.sh` | an encrypted, versioned bucket over `https` |

`tests/shortcuts.sh` checks that every such line carries a `LAB SHORTCUT:` comment.

Every terminal that runs `tofu` needs `source store/.env` first. If a VM fails to start, an unfinished copy of it can
stay defined: `virsh -c qemu:///system undefine cap-db --nvram`.
