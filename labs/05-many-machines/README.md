# Unit 5 lab: many machines from one definition

Carries on from unit 4: the same VMs, configured by the same Ansible role. The copied blocks for `web-1` and `web-2` become one block
of each kind, with `for_each` over a set of names, the variable `web`. Change the set
and the fleet grows or shrinks: two VMs, then four, then two again. Only the VMs whose
names come or go are touched; the others and the network stay as they are. The network
moves to `10.20.5.0/24` so that it does not clash with unit 4's. Everything it creates
is named `fleet-*`. This folder is the finished, proven lab.

What changed from unit 4: `variables.tf` gains the set `web` with a validation rule (1
to 4 names) and loses `web_2_mac` and `data_disk_gib`; `main.tf` has one `for_each`
block of each kind instead of two copies; `network.tf` loses the reservation for `web-2`
(every VM gets its address from the DHCP range); `storage.tf` is gone, and with it the
data disk (every VM of the fleet is the same); `outputs.tf` has one map, `web_ips`,
instead of one output per VM; `vm.sh` gains a name form (`vm web-3 hostname`);
`verify.sh` takes no addresses, it walks over `web_ips`; `check.sh` is the practice
check.

Before you start: from units 1 to 4 you have OpenTofu and libvirt, your user in the
`libvirt` and `kvm` groups, the Ubuntu cloud image from episode 3, Ansible (unit 4),
and your folder `~/config-lab` with your key pair from episode 03. Nothing of unit 4 is
running: unit 4 ended with `tofu destroy` (`virsh -c qemu:///system list --all` shows
no `config-*` VM). 4 GiB of free memory for four 1 GiB VMs, 5 GiB free under
`/var/lib/libvirt`, and `10.20.5.0/24` is free: `ip -4 route` must not show
`10.20.5.0`.

What carries over from unit 4: your key pair, copied from `~/config-lab` below. The code
and the Ansible role of unit 4 come back in the start set of episode 23, with this
unit's names (`fleet-*`, `10.20.5.0/24`). Lost `~/config-lab`?
`bash ~/iac-labs/solutions/04-configuration/catch-up.sh` makes it again.

Install `jq`, a small tool that reads JSON
(OpenTofu prints outputs as JSON with `-json`):

```sh
sudo apt install -y jq
jq --version
```

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code
episode has a start set: the files with gaps (`TYPE HERE` lines) that you fill, and the
ready-made files that episode needs. It also holds the finished files
(`episodes/epNN/done`) and the typed lines (`episodes/epNN/answers`).

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/05-many-machines
mkdir -p ~/fleet && cd ~/fleet
# your key pair from episode 03, carried from unit 4: one key pair for the course
cp ~/config-lab/lab_key ~/config-lab/lab_key.pub .
cp -r $LAB/episodes/ep23/start/. .            # episode 23: variables.tf, main.tf
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`):
it holds every file the earlier episodes built, so you continue from a known state.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands.

| Episode | Start set | You type |
|---|---|---|
| 23 | `ep23` | the variable `web` and the first `for_each` lines in `main.tf` |
| 24 | `ep24` | the `validation` block of the variable `web` (1 to 4 names) |
| 25 | `ep25` | `fleet.auto.tfvars` |
| 26 | `ep26` | the practice task; `check.sh` comes ready-made |

## Commands

```sh
# Episode 23: one block for the whole fleet
tofu init
tofu fmt -check                               # on your own: layout is right: no file is listed
# Plan: 9 to add: the network, and 4 objects for each of web-1 and web-2
tofu plan
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)
./verify.sh                                   # on your own: every VM in web_ips: RESULT: PASS

# Episode 24: change the set. The start set adds the validation block of web with one
# gap, the rule: 1 to 4 names, as many as this host fits. Type it first.
cp -r $LAB/episodes/ep24/start/. .
# a map: { "web-1" = "10.20.5.1xx", "web-2" = ... }
tofu output web_ips
# Grow: four names. -var sets a variable for this one command only; it is not
# remembered.
# Plan: 8 to add, 0 to change, 0 to destroy
tofu plan -var 'web=["web-1","web-2","web-3","web-4"]'
tofu apply -var 'web=["web-1","web-2","web-3","web-4"]'    # type yes
# -var was for that one command: a plain plan wants the default, two names, back
# Plan: 0 to add, 0 to change, 8 to destroy (web-3 and web-4; do not apply it)
tofu plan
# a new inventory: four VMs now
tofu output -raw ansible_inventory > ansible/inventory.ini   # on your own
# web-1 and web-2: changed=0; web-3 and web-4: configured
(cd ansible && ansible-playbook -i inventory.ini site.yml)
# four different pages
for ip in $(tofu output -json web_ips | jq -r '.[]'); do curl -s "http://$ip"; done
source vm.sh
vm web-3 hostname                             # the name form of the helper: web-3

# Remove one from the middle: only web-2 would go, the others are not touched.
# (Plan only, not applied.)
# Plan: 0 to add, 0 to change, 4 to destroy
tofu plan -var 'web=["web-1","web-3","web-4"]'

# Episode 25: shrink back to two, with a .tfvars file. A file named
# *.auto.tfvars is read by every plan and apply, without a flag. Copy the start set and
# type the one gap of fleet.auto.tfvars first: web = ["web-1", "web-2"]
cp -r $LAB/episodes/ep25/start/. .
# Plan: 0 to add, 0 to change, 8 to destroy (web-3 and web-4)
tofu plan
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini   # on your own
./verify.sh                                   # on your own: every VM in web_ips: RESULT: PASS
```

## Episode 25: the planned error

Five names break the validation rule: the plan stops before anything is built. The
fixture, the real output and the fix are in `episodes/ep25/error/`.

```sh
tofu plan -var 'web=["web-1","web-2","web-3","web-4","web-5"]'  # Invalid value ...
```

## Episode 26: the practice

First copy the start set, before you change anything: `cp -r $LAB/episodes/ep26/start/. .`
(it brings `check.sh`). Then change the fleet to three VMs named `app-1`, `app-2` and `app-3`, through the variable
only (`main.tf` stays as it is; the file `fleet.auto.tfvars` wins over the default in
`variables.tf`). Lower the limit in the validation rule from four to three, and add a
second `validation` block, on the variable `memory_mib`: it refuses a value outside 512 to 4096
(the rule has the shape of the one you know: a condition built with comparisons and `&&`, and an
`error_message`).
Apply it, make a new inventory, run the playbook, then `./check.sh`: it shows FAIL
lines first, each with a `hint:` line, and PASS when you are done. Stuck for 15 minutes:
open hint 1 with `./check.sh --hint 1` (or read `solutions/05-many-machines/HINTS.md`).
A worked solution is in `solutions/05-many-machines/` at the top of this repo: try the
task first.

```sh
./check.sh                                    # the practice check: RESULT: PASS
# the unit ends with the machines gone; unit 6 builds its own from code
./cleanup.sh                                  # type yes: removes the fleet
virsh -c qemu:///system list --all            # no fleet-* VMs
virsh -c qemu:///system vol-list default      # no fleet-* volumes
virsh -c qemu:///system net-list --all        # no fleet-net
```

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation: for_each, variables](https://opentofu.org/docs/language/meta-arguments/for_each/).

| Episode | Seen, not taught |
|---|---|
| 23 | the `for` expression and `locals` of the map output; the `validation` block (typed in episode 24) |
| 24 | `count` and its index shift (one diagram only) |
| 25 | none |

## Lab shortcuts

Shortcuts that are fine in a throwaway lab and wrong on real servers. Each one carries a
`LAB SHORTCUT:` comment where it sits.

| Habit | Where | The real way |
|---|---|---|
| Passwordless sudo for the lab user | `cloud-init.yaml` | sudo asks, or lists cmds |
| No host-key check, no known_hosts | `vm.sh`, `inventory.tftpl` | keep both |
| A key with no passphrase | your key pair from episode 03 | a passphrase and an ssh agent |

## Notes

Make a new `inventory.ini` after every `tofu apply` that adds or removes a VM.
`-var` is not remembered: after `tofu apply -var 'web=[...four names...]'`, a plain
`tofu plan` plans to go back to the default (two VMs). Read the plan's last line before
you type yes. Renaming a VM (`web-2` to `www-2`) is a new name: the plan destroys one
VM and builds another. If a VM fails to start, an unfinished copy of it can stay
defined: `virsh -c qemu:///system undefine fleet-web-3 --nvram`. The VMs have a serial
console: `virsh -c qemu:///system console fleet-web-1` (leave with `Ctrl` and `]`).

`./cleanup.sh` (type `yes`, or `./cleanup.sh --yes`) runs `tofu destroy`, then removes
the objects this unit creates, by their exact names (`fleet-web-1` to `fleet-web-4`,
their disks and `fleet-net`: it prints the list first and asks), deletes `fleet.auto.tfvars` and
`ansible/inventory.ini`, and lists what remains. It never touches the Ubuntu image or
`lab_key`.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

## Tests of the lab itself

`tests/skeleton.sh` (start sets plus answers equal the finished files),
`tests/shortcuts.sh` (every shortcut is tagged), `tests/check-negative.sh` (the
practice check tells right from wrong) and `tofu test`.
