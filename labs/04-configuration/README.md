# Unit 4 lab: configure the VMs with Ansible

Carries on from unit 3: the same two VMs, network and data disk. nginx and the web page leave cloud-init: an Ansible role
does that now. cloud-init keeps the first-boot work (the user, its key, the data disk).
Run the playbook once and nginx is installed on both VMs. Run it again and it reports
`changed=0`: nothing left to change. The network moves to `10.20.4.0/24` so that it
does not clash with unit 3's. Everything it creates is named `config-*`. This folder is
the finished, proven lab.

What changed from unit 3: `cloud-init.yaml` loses `packages`, `write_files` and
`runcmd`; `outputs.tf` gains `ansible_inventory` (and names the two addresses once, in
`locals`); new `inventory.tftpl`; new folder `ansible/` with `site.yml` and the role
`roles/nginx` (`tasks`, `templates`, `handlers`); `verify.sh` also asks Ansible;
`check.sh` is the practice check.

Before you start: from units 1 to 3 you have OpenTofu and libvirt, your user in the
`libvirt` and `kvm` groups (so you may use `/dev/kvm`), the Ubuntu cloud image from
episode 3, and your folder `~/storage` with your key pair from episode 03. Nothing of
unit 3 is running: unit 3 ended with `tofu destroy` (`virsh -c qemu:///system list
--all` shows no `storage-*` VM). 5 GiB are free under `/var/lib/libvirt`, and
`10.20.4.0/24` is free: `ip -4 route` must not show `10.20.4.0`. Ansible is new: this
unit installs it (below).

What carries over from unit 3: your key pair, copied from `~/storage` below. The code of
units 2 and 3 comes back in the start set of episode 19, with this unit's names
(`config-*`, `10.20.4.0/24`). Lost `~/storage`?
`bash ~/iac-labs/solutions/03-storage/catch-up.sh` makes it again.

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code
episode has a start set: the files with gaps (`TYPE HERE` lines) that you fill, and
the ready-made files that episode needs. It also holds the finished files
(`episodes/epNN/done`) and the typed lines (`episodes/epNN/answers`).

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/04-configuration
mkdir -p ~/config-lab && cd ~/config-lab
# your key pair from episode 03, carried from unit 3: one key pair for the course
cp ~/storage/lab_key ~/storage/lab_key.pub .
cp -r $LAB/episodes/ep19/start/. .            # episode 19
```

The episode 19 start set holds everything that came before, ready-made: the files of
units 2 and 3 (network, storage, VMs), `cloud-init.yaml` without nginx, `vm.sh`,
`verify.sh` and `cleanup.sh`. The playbook and the nginx role come with episode 20's
start set. Stuck at episode NN? Copy its start set again
(`cp -r $LAB/episodes/epNN/start/. .`).

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands.

| Episode | Start set | You type |
|---|---|---|
| 19 | `ep19` | `inventory.tftpl` (the machines OpenTofu hands to Ansible) |
| 20 | `ep20` | `ansible/site.yml` (the play) and the page template; the role's tasks and handler are ready-made |
| 21 | `ep21` | one line: a second line in the page template |
| 22 | `ep22` | the practice task; `check.sh` and `practice/` come ready-made |

## Install Ansible

On your computer (the control node; the VMs need nothing, they already have Python 3).
This is the way the Ansible documentation shows for systems like Ubuntu, with `pipx`
(https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html).
The version is locked. `setup/04-ansible.sh` (in the repo root) runs the four commands:

```sh
sudo apt install -y pipx
# ansible-core: Ansible and its built-in modules, all this lab needs
pipx install ansible-core==2.22.0
# puts ~/.local/bin on your PATH: log out and back in, or open a new terminal
pipx ensurepath
ansible --version                       # core 2.22.0
```

(`sudo apt install ansible` also works on Ubuntu 26.04, with an older version.)

## Commands

```sh
# Episode 19: first type the three gaps in inventory.tftpl, then build
tofu init
tofu validate
# Plan: 11 to add, 0 to change, 0 to destroy
tofu plan
tofu apply                                    # type yes: two VMs, with no nginx yet
# the list of machines, written by OpenTofu from your template (the folder ansible/ is
# made here; episode 20's start set fills it with the playbook and the role)
mkdir -p ansible
tofu output -raw ansible_inventory > ansible/inventory.ini
cat ansible/inventory.ini                     # [web] with two lines, then [web:vars]
# changed inventory.tftpl after the apply? The output still holds the old text:
# run tofu apply again (it changes no VM), then save inventory.ini again
cd ansible                                    # run Ansible from this folder
# episode 19 ends here: the ad-hoc command, two times "pong" (UNREACHABLE in the first
# minute after the apply: the VMs are still booting; wait and run it again)
ansible web -i inventory.ini -m ansible.builtin.ping
# Episode 20: a new terminal in ~/config-lab. Copy the start set to get site.yml and the
# role, type the play; the first run shows PLAY RECAP with changed=3 on both VMs
cp -r $LAB/episodes/ep20/start/. .
cd ansible                                    # run Ansible from this folder
ansible-playbook -i inventory.ini site.yml
curl "http://$(tofu -chdir=.. output -raw web_1_ip)"          # Hello from web-1
curl "http://$(tofu -chdir=.. output -raw web_2_ip)"          # Hello from web-2

ansible-playbook -i inventory.ini site.yml    # second run: changed=0 on both VMs

# Episode 21: a new terminal in ~/config-lab. Copy the start set (the page template with
# its one line to type), then look before you leap: shows the change, applies nothing
cp -r $LAB/episodes/ep21/start/. .
cd ansible
ansible-playbook -i inventory.ini site.yml --check --diff
# applies it: changed=2 (the template and the handler)
ansible-playbook -i inventory.ini site.yml
cd ..

./verify.sh "$(tofu output -raw web_1_ip)" "$(tofu output -raw web_2_ip)"
```

A planned error (episode 21): `ansible-playbook site.yml` without `-i inventory.ini`
finds no machines. Its real output and the fix are in `episodes/ep21/error/`.

## Episode 22: the practice

Write a second role, `ncdu`. It installs the package `ncdu` and puts a config file
`/etc/ncdu.conf` on both VMs, with the VM's own name in it (use a template, like the
nginx role). A half-written role is in `practice/ncdu-skeleton/roles/ncdu/`: copy it
to `ansible/roles/ncdu/`, fill the gaps, add `- ncdu` to `ansible/site.yml`. Run the
playbook twice: the first run changes 2 things on each VM, the second `changed=0`.

```sh
cp -r $LAB/episodes/ep22/start/. .            # check.sh and practice/, first
cp -r practice/ncdu-skeleton/roles/ncdu ansible/roles/
./check.sh                                    # first: RESULT: FAIL, with hints
# fill the gaps, add "- ncdu" to ansible/site.yml, then look before you leap
cd ansible
# shows the two new tasks as changed and the new ncdu.conf text; applies nothing
ansible-playbook -i inventory.ini site.yml --check --diff
ansible-playbook -i inventory.ini site.yml    # first run: changed=2 on each VM
ansible-playbook -i inventory.ini site.yml    # second run: changed=0
cd ..
./check.sh                                    # when the role works: RESULT: PASS
# the unit ends: the code (and your ncdu role) stays, the machines go; unit 5 builds its
# own from code
tofu destroy                                  # type yes: VMs, network, pool and disks
virsh -c qemu:///system list --all            # no config-web-1, config-web-2
```

Stuck for 15 minutes: open hint 1 with `./check.sh --hint 1` (or read
`solutions/04-configuration/HINTS.md`). A worked solution is in
`solutions/04-configuration/` at the top of this repo: try the task first.

## Clean up

```sh
./cleanup.sh                                  # type yes, or ./cleanup.sh --yes
```

It runs `tofu destroy`, removes the objects this unit creates, by their exact names
(`config-web-1`, `config-web-2`, their disks, `config-net`, the pool `config-data` with
its volume and its own folder (a pool of that name with another folder is left alone);
it prints the list first and asks; anything of yours that merely starts
with `config-` stays), removes `ansible/inventory.ini` (a generated file; never edit it by hand, make a
new one instead) and your copy `ansible/roles/ncdu`, and lists what remains. It never
touches the Ubuntu image, `lab_key` or `practice/`.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`. Check by hand:

```sh
virsh -c qemu:///system pool-list --all       # no config-data
virsh -c qemu:///system vol-list default      # no config-* volumes
virsh -c qemu:///system list --all            # no config-web-1, config-web-2
virsh -c qemu:///system net-list --all        # no config-net
```

## Notes

Run Ansible only after `cloud-init` has finished on the VM: the first task of the role
waits for it (`cloud-init status --wait`), so the playbook does not fight cloud-init
for the package manager. Make a new `inventory.ini` after every `tofu apply` that
replaces a VM: the address can change. If a VM fails to start, an unfinished copy of
it can stay defined: `virsh -c qemu:///system undefine config-web-1 --nvram`. When
a VM does not come up, `virsh -c qemu:///system console config-web-1` shows its boot.

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [Ansible documentation](https://docs.ansible.com/ansible/latest/).

| Episode | Seen, not taught |
|---|---|
| 19 | `locals` (one sentence); `setup/04-ansible.sh` (the `pipx` install, run and not explained); the changed `cloud-init.yaml` |
| 20 | `roles/nginx/handlers/main.yml` and `notify` (explained in ep 21); the Jinja page template (one line) |

## Lab shortcuts

Shortcuts that are fine in a throwaway lab and wrong on real servers. Each one carries
a `LAB SHORTCUT:` comment where it sits.

| Habit | Where | The real way |
|---|---|---|
| Passwordless sudo for the lab user | `cloud-init.yaml` | sudo asks, or lists cmds |
| No host-key check, no known_hosts | `vm.sh`, `inventory.tftpl` | keep both |
| A key with no passphrase | your key pair from episode 03 | a passphrase and an agent |

## Tests of the lab itself

`tests/skeleton.sh` (start sets plus answers equal the finished files),
`tests/shortcuts.sh` (every shortcut is tagged), `tests/check-negative.sh` (the
practice check tells right from wrong) and `tofu test` (plan-only checks in
`tests/vm.tftest.hcl`, run in this folder; your own folder has no `tests/`).
