# Unit 1 lab: your first VM from code

Builds one Ubuntu 26.04 VM (2 vCPU, 2 GiB memory, 10 GiB disk) with OpenTofu and
libvirt/KVM, installs nginx with cloud-init, checks it, then destroys it. Everything it
creates is named `first-vm-*`. This folder is the finished, proven lab.

Before you start: `bash setup/host-check.sh`, `bash setup/02-install.sh` (then log out
and back in) and `bash setup/03-ubuntu-image.sh`, from the top folder of this repo.

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. The number in `TYPE HERE (3)` is how many lines you type there. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code
episode has a start set: the files with gaps (`TYPE HERE` lines) that you fill, and
the ready-made files that episode needs. It also holds the finished files
(`episodes/epNN/done`) and the typed lines (`episodes/epNN/answers`).

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/01-first-vm
mkdir -p ~/first-vm && cd ~/first-vm
cp -r $LAB/episodes/ep05/start/. .            # episode 05: versions.tf, variables.tf
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`):
it holds every file the earlier episodes built, so you continue from a known state.
Your key pair is not in a start set (it is yours, and git ignores it): copy it from the
lab folder with the episode 07 line below.

| Episode | Start set | You type |
|---|---|---|
| 05 | `ep05` | `versions.tf`, the variables `name` and `memory_mib` |
| 06 | `ep06` | `cloud-init.yaml` |
| 07 | `ep07` | disk, cloud-init disk and two file paths in `main.tf` |
| 08 | `ep08` | the outputs `vm_name` and the head of `vm_ip` |
| 09, 10 | `ep09` | nothing: `vm.sh`, `verify.sh`, `cleanup.sh` come ready-made |
| 11 | `ep11` | the practice task; `check.sh` comes ready-made |

## Commands

```sh
# Episode 03: your ssh key pair, made once in the lab folder itself (git ignores it)
# LAB SHORTCUT: -N '' gives the throwaway key no passphrase. Real keys keep one.
cd ~/iac-labs/labs/01-first-vm
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only
ls lab_key*                                   # lab_key (private) and lab_key.pub (public)
# Episode 05: the pins and the variables, then the first init
# versions.tf holds three facts: OpenTofu 1.13.10, the provider dmacvicar/libvirt at
# exactly 0.9.9, and where libvirt runs, qemu:///system (the gaps' hint lines say so)
tofu init                                     # downloads the provider from the registry
ls .terraform.lock.hcl                        # the lock file: the provider's exact build
tofu validate                                 # Success! The configuration is valid.
tofu fmt                                      # fixes the layout; lists the files it changed
# Episode 06: cloud-init.yaml, checked before any VM exists
cp -r $LAB/episodes/ep06/start/. .            # cloud-init.yaml with its gaps
# WARNING lines are about system files only an administrator can read: ignore them,
# and read the last line (Valid schema cloud-init.yaml, or the error with its line)
cloud-init schema --config-file cloud-init.yaml
tofu fmt -check                               # layout is right: no file is listed
# Episode 07: your key pair from episode 03, then the start set (it replaces files of
# the same name). The plan reads lab_key.pub; episode 09 logs in with lab_key
cd ~/first-vm
cp $LAB/lab_key $LAB/lab_key.pub .            # both halves, from the lab folder
cp -r $LAB/episodes/ep07/start/. .            # main.tf with its gaps
# Plan: 4 to add, 0 to change, 0 to destroy
tofu plan
# Episode 09: the ready-made scripts, then apply, wait, check the VM from outside
cp -r $LAB/episodes/ep09/start/. .            # vm.sh, verify.sh, cleanup.sh
tofu apply                                    # type yes
./verify.sh "$(tofu output -raw vm_ip)"       # ssh, cloud-init, nginx, the web page
```

OpenTofu waits for the VM's address by itself: the interface has `wait_for_ip`, so the
plan has four resources and no helper script.

### Episode 08: the order of work, references and `depends_on`

OpenTofu does not build in the order of the file. It reads what each block refers to: the
domain uses the disk volume and the cloud-init volume, so those are built first, and a
destroy runs backwards. These references are the arrows of the dependency graph:

```sh
cp -r $LAB/episodes/ep08/start/. .            # outputs.tf with its gaps
# after tofu init: one line for every arrow; "A -> B" means B is built before A
# (the sed only makes the lines shorter: it takes out the [root] and (expand) noise)
tofu graph | grep -- '->' |
  sed -E 's/\[root\] //g; s/ \((expand|close)[^)]*\)//g; s/"//g; s/^[[:space:]]+//' |
  sort
```

When one resource needs another but never mentions it (a rule that must exist before a
VM starts, say), a `depends_on = [libvirt_domain.web]` line adds the arrow by hand. This
lab needs none: every order here follows from a reference. Use `depends_on` rarely, with a
comment that says why (the OpenTofu documentation, "depends_on", has the rules).

### Episode 10: a change is shown as `~`, and it is not "no restart"

`~` in a plan means the object stays in the state and its settings change. For a VM here
it is a stop and a start: the provider stops the domain, changes its definition and
starts it again, so the VM restarts (a new boot, and the address may change). Prove it:

```sh
source vm.sh                                  # the helper that reaches the VM by ssh
ip=$(tofu output -raw vm_ip)                  # vm.sh needs the address in $ip
vm uptime -s                                  # when the VM booted: remember this time
# Plan: 0 to add, 1 to change, 0 to destroy: one ~ line, memory
tofu plan -var memory_mib=3072
tofu apply -var memory_mib=3072               # type yes
ip=$(tofu output -raw vm_ip)                  # the address may have changed
vm uptime -s                                  # a new time: the VM restarted
tofu apply                                    # type yes: back to the default memory
# A new name cannot be made in place: libvirt knows each object by its name. Only read
# this plan, never apply it: it would destroy the VM and build another one
# Plan: 4 to add, 0 to change, 4 to destroy: four -/+ lines, each name "# forces replacement"
tofu plan -var name=second-vm
tofu destroy                                  # type yes
virsh -c qemu:///system list --all            # no first-vm-web
# no first-vm-disk.qcow2, no first-vm-init.iso
virsh -c qemu:///system vol-list default
```

`-/+` is the other kind of change: the object cannot be changed where it stands, so the
plan destroys it and creates a new one. A line ending in `# forces replacement` names the
setting that makes it so. A new name does it here, for the disk, the cloud-init disk and the
VM alike. Nothing is applied: a plan only reads, and your VM is untouched.

The real-world answer to a restart you cannot afford is a rolling change: build the new
VM first, then remove the old one (`create_before_destroy`, a lifecycle setting that
this course only names; the OpenTofu documentation covers it).

## When the VM does not come up

The domain has a serial console, so you can watch it boot and see the login prompt.
Press `Ctrl` and `]` to leave.

| Question | Command |
|---|---|
| Is it running? | `virsh -c qemu:///system list --all` |
| What does it print while booting? | `virsh -c qemu:///system console first-vm-web` |
| Did cloud-init finish? | `vm cloud-init status --long` |
| What did cloud-init do? | `vm sudo tail -n 40 /var/log/cloud-init-output.log` |
| What does OpenTofu know? | `tofu show` |
| Is the YAML valid? | `cloud-init schema --config-file cloud-init.yaml` |

`vm` is the helper of `vm.sh` (`source vm.sh`, with the VM's address in `$ip`): it runs one
command on the VM over ssh, with no terminal, so a pager such as `less` cannot work with
it. `tail -n 40` prints the last 40 lines and returns.

To see the boot, restart the VM first: `virsh -c qemu:///system shutdown first-vm-web`,
wait until `list --all` says "shut off", then `virsh -c qemu:///system start
first-vm-web` and the console command. (`destroy` is the power cord: it can lose
writes.)

## Episode 11: the practice

First build the VM again from your code with `tofu apply` (episode 10 destroyed it),
then copy the start set: `cp -r $LAB/episodes/ep11/start/. .` (it brings `check.sh`).
Set the VM's memory to 1536 MiB in `variables.tf` (the same kind of change episode 10
showed: the VM restarts, so `check.sh` waits for it), add the output `vm_memory_mib` (the domain's `memory`) to `outputs.tf`, run
`tofu apply`, then `./check.sh`. Stuck for 15 minutes: open hint 1 with
`./check.sh --hint 1` (or read `solutions/01-first-vm/HINTS.md`). A worked solution is
in `solutions/01-first-vm/`: try the task first.

The unit ends with the VM destroyed by you: the code in `~/first-vm` is what you keep,
and unit 2 builds its own VMs from code. That also keeps memory free for the later units.

```sh
./check.sh                                    # RESULT: PASS
tofu destroy                                  # type yes: the code stays, the VM goes
virsh -c qemu:///system list --all            # no first-vm-web
```

Unit 2 carries `~/first-vm` forward: your key pair (`lab_key`, `lab_key.pub`) is copied
from it. Lost the folder? `bash ~/iac-labs/solutions/01-first-vm/catch-up.sh` makes it
again (the files and your key pair, no VM).

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation](https://opentofu.org/docs/), [cloud-init documentation](https://docs.cloud-init.io/).

| Episode | Seen, not taught |
|---|---|
| 05 | `tofu fmt` (one sentence); `required_version` |
| 06 | the passwordless `sudo` line (the lab shortcut, said once) |
| 07 | `wait_for_ip`; `memory` and `vcpu` arguments |
| 08 | `depends_on` (one sentence and a link); `tofu show` |
| 09 | `verify.sh` as a list of checks; host-key options in `vm.sh` (lab shortcut); `cloud-init status --long`; `/var/log/cloud-init-output.log` |
| 10 | `uptime` as the proof of a restart |

## Lab shortcuts

Shortcuts that are fine in a throwaway lab and wrong on real servers. Each one carries a
`LAB SHORTCUT:` comment where it sits.

| Habit | Where | The real way |
|---|---|---|
| Passwordless sudo for the lab user | `cloud-init.yaml` | sudo asks, or lists cmds |
| No host-key check, no known_hosts | `vm.sh` | keep both: ssh compares the key |
| A key with no passphrase | `ssh-keygen` above | a passphrase and an ssh agent |
| Your user in the `libvirt` group (root-equivalent) | `setup/02-install.sh` | a separate admin account |

## Clean up

`./cleanup.sh` (type `yes`, or `./cleanup.sh --yes`) runs `tofu destroy`, then removes
the objects this unit creates, by their exact names (`first-vm-web`, `first-vm-disk.qcow2`,
`first-vm-init.iso`: it prints the list first and asks), and lists what remains. A VM or
disk of yours that merely starts with `first-vm-` stays. It never touches the Ubuntu image
or `lab_key`.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

## Tests of the lab itself

`tests/skeleton.sh` (start sets plus answers equal the finished files),
`tests/shortcuts.sh` (every shortcut is tagged), `tests/check-negative.sh` (the
practice check tells right from wrong) and `tofu test`.
