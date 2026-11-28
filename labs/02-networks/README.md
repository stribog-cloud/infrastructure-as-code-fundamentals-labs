# Unit 2 lab: two VMs on a private network

Builds a private virtual network (`10.20.2.0/24`, NAT, its own DHCP and DNS) and puts
two Ubuntu 26.04 VMs on it (1 GiB memory each): `web-1` takes any address from the DHCP
range, `web-2` always gets `10.20.2.10`. Each VM reaches the other by name. Everything
it creates is named `networks-*`. This folder is the finished, proven lab.

What changed from unit 1: new `network.tf`; `main.tf` holds two copies of the VM blocks
(`web_1`, `web_2`) and the VMs use our network instead of `default`; the network name
joins `wait_for_ip`; outputs per VM; memory 1 GiB.

Before you start: from unit 1 you have OpenTofu and libvirt (`setup/02-install.sh`),
your user in the `libvirt` and `kvm` groups (so you may use `/dev/kvm`), the Ubuntu
cloud image from episode 3 in the default pool, and your folder `~/first-vm` with your
key pair (`lab_key`, `lab_key.pub`) from episode 03. Nothing of unit 1 is running: unit
1 ended with `tofu destroy` (`virsh -c qemu:///system list --all` shows no
`first-vm-web`). Check that `10.20.2.0/24` is free: `ip -4 route` must not show
`10.20.2.0`. (libvirt's `default` network uses `192.168.122.0/24`.)

What carries over from unit 1: your key pair, copied from `~/first-vm` below, and the
habits of unit 1 (init, plan, apply, destroy). The code is new: the start set of
episode 12 holds unit 1's code grown to a network and two VMs. Lost `~/first-vm`?
`bash ~/iac-labs/solutions/01-first-vm/catch-up.sh` makes it again, then go on.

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
LAB=~/iac-labs/labs/02-networks
mkdir -p ~/networks && cd ~/networks
# your key pair from episode 03, carried from unit 1: one key pair for the course
cp ~/first-vm/lab_key ~/first-vm/lab_key.pub .
cp -r $LAB/episodes/ep12/start/. .            # episode 12: the network and web-1
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`):
it holds every file the earlier episodes built, so you continue from a known state.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands.

| Episode | Start set | You type |
|---|---|---|
| 12 | `ep12` | `network.tf`, web-1's network lines, the page line |
| 13 | `ep13` | the reservation (`hosts`), the variable `web_2_mac`, `mac` |
| 14 | `ep14` | the practice task; `check.sh` comes ready-made |

## Commands

```sh
# Episode 12: the network, web-1 and web-2 (planned, not applied yet)
tofu init
tofu validate                                 # Success! The configuration is valid.
tofu fmt -check                               # layout is right: no file is listed
# Plan: 9 to add, 0 to change, 0 to destroy
tofu plan
# Episode 13: the reservation, and the names
# keep your own files; add the ready-made scripts of this episode
cp $LAB/episodes/ep13/start/{verify.sh,vm.sh,cleanup.sh} .
# type the reservation (network.tf), web_2_mac (variables.tf) and the mac line (main.tf)
tofu validate
tofu plan                                     # still 9 to add: nothing exists yet
tofu apply                                    # type yes
tofu output                                   # web_1_ip, web_2_ip = "10.20.2.10"
./verify.sh "$(tofu output -raw web_1_ip)" "$(tofu output -raw web_2_ip)"
virsh -c qemu:///system net-dhcp-leases networks-net
tofu destroy                                  # type yes
virsh -c qemu:///system net-list --all        # no networks-net
virsh -c qemu:///system list --all            # no networks-web-1, networks-web-2
virsh -c qemu:///system vol-list default      # no networks-* volumes
```

The names work inside the VMs, not on your computer: your computer's resolver does not
ask libvirt's DNS, so `getent hosts web-2` on your computer prints nothing and exits 2
(`episodes/ep13/error/`). Run it in a VM: `source vm.sh`, set `ip` to a VM's address,
then `vm getent hosts web-2`.

## Changing a network replaces it

Plan only, nothing is applied: change the reserved address in `network.tf`
(`ip = "10.20.2.10"` to `10.20.2.11`) and run `tofu plan`. The network shows `-/+`
(destroy and create again): it would be replaced under the running VMs. Change the
line back, `tofu plan` reads `No changes.` So define a network once, and do not add
reservations to a network that has VMs on it.

## When a VM does not come up

The domains have a serial console: `virsh -c qemu:///system console networks-web-1`
(leave with `Ctrl` and `]`; restart the VM first to see the boot). More in unit 1.

## Episode 14: the practice

First build the two VMs again from your code with `tofu apply` (episode 13 destroyed them),
then copy the start set, before you change anything: `cp -r $LAB/episodes/ep14/start/. .`
(it brings `check.sh`). Then add a third VM, `web-3`, on the same network: copy the `web_2` block (volume,
cloud-init disk, init volume, domain, address data source) in `main.tf`, rename it to
`web-3` (the page then says "Hello from web-3"), and add the output `web_3_ip` to
`outputs.tf`. Do not copy the `mac` line: a reservation would replace the network under
the running VMs. Predict the plan (`Plan: 4 to add`), `tofu apply`, then `./check.sh`.
Stuck for 15 minutes: open hint 1 with `./check.sh --hint 1` (or read
`solutions/02-networks/HINTS.md`). A worked solution is in `solutions/02-networks/`:
try the task first.

The unit ends with the VMs and the network destroyed by you: the code in `~/networks`
is what you keep, and unit 3 builds its own machines from code.

```sh
./check.sh                                    # RESULT: PASS
tofu destroy                                  # type yes: the code stays, the VMs go
virsh -c qemu:///system list --all            # no networks-web-1, -2, -3
virsh -c qemu:///system net-list --all        # no networks-net
```

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation](https://opentofu.org/docs/), [libvirt network XML](https://libvirt.org/formatnetwork.html).

| Episode | Seen, not taught |
|---|---|
| 12 | the NAT line (`forward`); `autostart`; `local_only`; `variables.tf` |
| 13 | `getent hosts`; `ping`; `net-dhcp-leases`; `verify.sh`; `vm.sh`; `cleanup.sh` |
| 14 | `check.sh` |

## Lab shortcuts

Shortcuts that are fine in a throwaway lab and wrong on real servers. Each one carries a
`LAB SHORTCUT:` comment where it sits.

| Habit | Where | The real way |
|---|---|---|
| Passwordless sudo for the lab user | `cloud-init.yaml` | sudo asks, or lists cmds |
| No host-key check, no known_hosts | `vm.sh` | keep both: ssh compares the key |
| A key with no passphrase | your key pair from episode 03 | a passphrase and an ssh agent |

## Clean up

`./cleanup.sh` (type `yes`, or `./cleanup.sh --yes`) runs `tofu destroy`, then removes
the objects this unit creates, by their exact names (`networks-web-1`, `networks-web-2`,
their disks and `networks-net`: it prints the list first and asks), and lists what
remains. Anything of yours with another name stays. It never touches the Ubuntu image or
`lab_key`.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

## Tests of the lab itself

`tests/skeleton.sh` (start sets plus answers equal the finished files),
`tests/shortcuts.sh` (every shortcut is tagged), `tests/check-negative.sh` (the practice
check tells right from wrong) and `tofu test` (plan-only checks in `tests/vm.tftest.hcl`,
run in this folder; your own folder has no `tests/`).
