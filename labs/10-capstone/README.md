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

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code episode has a start set: a complete
working folder with the files with gaps (`# TYPE HERE (n): what to type` lines) that you fill, and every ready-made
file that episode needs (code, modules, roles, scripts, packer and store files). The finished files are in
`episodes/epNN/done` and the typed lines in `episodes/epNN/answers`; the practice's are in `solutions/10-capstone/`.

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/10-capstone
mkdir -p ~/capstone && cd ~/capstone
# your key pair from episode 03, carried from unit 9: one key pair for the course
cp ~/environments/lab_key ~/environments/lab_key.pub .
cp -r $LAB/episodes/ep45/start/. .            # episode 45: network.tf, main.tf
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`): it holds every file the earlier
episodes built, so you continue from a known state. Your `lab_key` and your state are not in a start set: they stay.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands. A file you `source` (the store's keys) holds for that one terminal only: type `source store/.env` again in every terminal that runs `tofu` against the store, as each episode's commands show.

| Episode | Start set | You type |
|---|---|---|
| 45 | `ep45` | the back network in `network.tf`, the two networks in `locals` of `main.tf` |
| 46 | `ep46` | the load balancer and the changed lines of the database in `main.tf` |
| 47 | `ep47` | nothing: the roles, `verify.sh`, `check.sh` and `integration.sh` come ready-made |
| 48 | `ep48` | the default of `web` in `variables.tf` |
| 49 | `ep49` | the practice task; `check.sh` comes ready-made |

`tests/skeleton.sh` (in this folder) proves that every skeleton plus its answers equals `done`, and that every set
passes `tofu validate` and `tofu fmt -check`. This folder is the finished, proven lab (equal to `episodes/ep47/done`;
`ep48` is the worked change that is undone again).

Carries on from unit 9 (and builds on unit 8's module and golden image). What changed: `network.tf` has two networks, with two DHCP reservations (unit 2) for the
load balancer and the database; `modules/vm` takes a list of networks (`networks`, one card each, instead of one
`network` name; a VM on one network passes a list of one) and gives DHCP to every card (a cloud-init network config);
the module reports one address per network (`ips`); `main.tf` calls the module three times (`lb`, `web` with
`for_each`, `db`); the Packer template takes the package list as a variable and the image is version 3 (nginx and
PostgreSQL, both installed but switched off); `ansible/` has three roles, `lb`, `web` and `db`; `vm.sh` knows every
machine by name (`vm db <command>`); `check.sh` is the final assessment. The timing from unit 8 is gone.

Before you start: from units 1 to 9 you have OpenTofu, Packer and libvirt, your user in the `libvirt` and `kvm` groups
(so you may use `/dev/kvm`), the Ubuntu cloud image from episode 3, Ansible (unit 4), `jq` (unit 5), the store's
package and its data (unit 7), and your folder `~/environments` with your key pair from episode 03 and the store's keys
in `~/environments/store/.env`. Nothing of unit 9 is running: unit 9 ended with both environments destroyed and
`store/stop.sh` (`virsh -c qemu:///system list --all` shows no `dev-*` or `prod-*` VM). About 6 GiB of free memory (four VMs: 1 GiB
each for lb, web-1 and web-2, 2 GiB for db), about 15 GiB free under `/var/lib` (the image, the four disks and Packer's
output), and `10.20.10.0/24` and `10.20.110.0/24` free: `ip -4 route` must show neither.

What carries over from unit 9: your key pair (copied above) and the store with its keys (episode 45 copies
`~/environments/store/.env`: one store, one set of keys); from unit 8, the VM module and the Packer template, which
the start sets hold in their capstone form. Lost `~/environments`?
`bash ~/iac-labs/solutions/09-environments/catch-up.sh` makes it again, with the store's keys.

```sh
# 1. Episode 45: the networks. Type into the gaps of network.tf and main.tf, delete the markers.
cp ~/environments/store/.env store/           # the store's keys from unit 9: the same store
store/start.sh                                # the state store (unit 7's)
# the keys, for this terminal: nothing is printed
source store/.env
tofu init                                     # Successfully configured the backend "s3"
# Plan: 12 to add (2 networks, 2 web servers x 5 objects)
tofu plan

# 2. Episode 46: the machines, and the golden image, version 3 (nginx and PostgreSQL,
#    switched off).
# a new terminal for this episode: the keys again, nothing is printed
source store/.env
cp -r $LAB/episodes/ep46/start/. .            # type into the gaps, delete the marker lines
tofu validate                                 # Error: Module not installed: two new module calls
tofu init
# 5 passed: tiers, networks, who is where, reservations
tofu test   # on your own
cd packer
# LAB SHORTCUT: no passphrase on the build key either; a real key has one.
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
packer init .
packer validate .   # on your own
packer build .                                # a few minutes
sudo install -m 0644 output-3/golden-ubuntu-26.04-v3.qcow2 /var/lib/libvirt/images/
cd ..
# Plan: 22 to add (2 networks, 4 machines x 5 objects)
tofu plan

# 3. Episode 47: build it, configure it (the roles and the integration test are ready-made).
# a new terminal for this episode: the keys again, nothing is printed
source store/.env
cp -r $LAB/episodes/ep47/start/. .
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini
# db, then the web servers, then lb
(cd ansible && ansible-playbook -i inventory.ini site.yml)
# again: changed=0 on every machine
(cd ansible && ansible-playbook -i inventory.ini site.yml)   # on your own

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
./verify.sh                                   # on your own: RESULT: PASS
./check.sh                                    # 8 PASS and 7 FAIL (the report machine is the practice)
# The integration test: shuts web-1 down, checks the load balancer, starts it again.
./integration.sh                              # RESULT: PASS
```

The database password is made by Ansible on its first run and saved in `ansible/db_password` (in `.gitignore`); the
web servers get it in `~/.pgpass`, so `psql` asks for nothing. Never commit it, never show it. Do not delete
the file while the stack is up: the role sets the password only when it makes the login, so a new file would hold a
password the database does not know, and `~/.pgpass` on the web servers would stop working (`./cleanup.sh` removes
the file together with the stack).

This shows the pattern, not a production database: backups, TLS and monitoring are out of scope.

### Episode 48: the worked change

A new terminal has no keys and no `vm` function: type `source store/.env` and `source vm.sh` first (nothing is printed), then copy the start set:

```sh
source store/.env
source vm.sh
cp -r $LAB/episodes/ep48/start/. .
```

**The worked change.** Add a third web server through the variable only: `$LAB/episodes/ep48` has
the one line (`"web-3"` in the default of `web` in `variables.tf`). `tofu apply` (`Plan: 5 to add`). Forget the
inventory and the playbook, and web-3 is refused by the database: `vm web-3 psql -h db -U app -d app -c 'select 1'`
prints `FATAL:  no pg_hba.conf entry for host ...`. Write the inventory again and run the playbook again: the same
command prints `(1 row)`. The load balancer and `pg_hba.conf` are written from the inventory, so both take in
`web-3`. Then take `web-3` out again and apply (the practice needs at most 5 machines).

**The practice task: the report machine.** Add a fifth machine, `report`, on the back network only, from the VM
module, with its own Ansible role (it reads from the database and prints a number with `db-report`), its own
inventory group (`reporting`) and a `pg_hba.conf` line for it, while the load balancer is still refused.
### Episode 49: the practice

The start set of episode 49 is a half-written solution (see `practice/README.md`). A new terminal has no keys: type
`source store/.env` first (nothing is printed), then copy the start set and fill its gaps:

```sh
source store/.env
cp -r $LAB/episodes/ep49/start/. .
```

`./check.sh` has the 8 checks of the final assessment and 7 for
the report machine. A worked solution is in `solutions/10-capstone/` at the top of this repo: try the task first.
Stuck for 15 minutes? Open hint 1 (`./check.sh --hint 1`, or `solutions/10-capstone/HINTS.md`), and hint 2 and then
hint 3 only if you are still stuck.

```sh
# the course ends as every unit does: the code stays, the machines go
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
destroys what OpenTofu knows (after loading `store/.env`), removes the objects of this unit that are still left
in libvirt, by exact name (`cap-lb`, `cap-web-1` to `cap-web-4`, `cap-db`, their disks, `cap-front` and
`cap-back`; it prints the list first and asks), removes `ansible/inventory.ini`, `ansible/db_password`, `packer/output-3` and the golden image file, and prints
the leftover check. It never touches the Ubuntu base image, your `lab_key`, or the store and its data.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

**Serial console.** Every VM has one: `virsh -c qemu:///system console cap-db` shows the boot and the login prompt
(leave with `Ctrl+]`). Use it when a VM does not come up and ssh does not answer.

### Undo the course setup (when you are done with the course)

`bash setup/undo-course-setup.sh` (from the repo root) lists what it will do and asks for `yes`; `--dry-run` only lists; `--packages` also removes
OpenTofu and Packer and their apt sources. It never removes you from the `libvirt` or `kvm` group, and never removes
QEMU or libvirt: it prints how to do those yourself.

| What the course installed | Where | Removed by |
|---|---|---|
| OpenTofu 1.13.10, Packer 1.16.3, held at those versions | apt packages `tofu`, `packer`; `apt-mark hold` | `--packages`; the hold: always |
| the OpenTofu and HashiCorp apt sources and keys | `/etc/apt/sources.list.d/`, `/etc/apt/keyrings/`, `/usr/share/keyrings/` | `--packages` |
| QEMU, libvirt, UEFI firmware, git, xorriso and the small tools | apt packages | by hand (`sudo apt remove`) |
| the `libvirt` and `kvm` groups for your user | your account | by hand (`sudo gpasswd -d $USER libvirt`) |
| the Ubuntu cloud image | `/var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img` | by hand |
| Ansible and the `ansible-core` package | `pipx` | `pipx uninstall ansible-core` |
| the state store: service, package, data, keys | `versitygw`, `/srv/s3`, `store/.env` | always (`store/remove.sh`) |
| the lab's ssh keys | `lab_key`, `packer/build_key` | always |

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [PostgreSQL pg_hba.conf](https://www.postgresql.org/docs/current/auth-pg-hba-conf.html), [Ansible documentation](https://docs.ansible.com/ansible/latest/).

| Episode | Seen, not taught |
|---|---|
| 45 | the nginx upstream file (ready-made); the module change (allowed in the lab build only) |
| 46 | the `packages` variable; the image build of version 3; services switched off |
| 47 | the roles (126 lines, not read); `ansible/db_password`; `scram-sha-256` |
| 48 | `integration.sh` (read as a list of steps) |

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `cloud-init.yaml` | a password, or `sudo` limited to named commands |
| passwordless `sudo` for the Packer build user, until the build ends | `packer/seed-user-data.pkrtpl`, `packer/ubuntu.pkr.hcl` | remove the user in the same way, and never reuse its key |
| host-key checking off, host keys not kept | `vm.sh`, `inventory.tftpl` | keep checking on and keep `known_hosts` |
| a key without a passphrase | your key pair from episode 03; the `-N ''` option of the build key's `ssh-keygen`, above | a passphrase and an agent |
| the state store on plain `http`, the state not encrypted (unit 7's `encryption.tf` is not carried over), no versioning | `store/lib.sh` | an encrypted, versioned bucket over `https` |
| the database password in a plain file on the machine that runs Ansible (mode 600, git-ignored) | `ansible/group_vars/all.yml`, `ansible/db_password` | a secrets manager that the playbook asks at run time |
| PostgreSQL's ready-made "snake-oil" TLS key, the same in every machine made from the image | the package, baked into the image | a certificate for each machine from your own certificate authority |

`tests/shortcuts.sh` checks that every such line carries a `LAB SHORTCUT:` comment.

Every terminal that runs `tofu` needs `source store/.env` first. If a VM fails to start, an unfinished copy of it can
stay defined: `virsh -c qemu:///system undefine cap-db --nvram`.
