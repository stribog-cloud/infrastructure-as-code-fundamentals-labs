# Unit 6 lab: one module, every machine

Carries on from unit 5: the same fleet code. The four blocks that describe a VM (its disk, its cloud-init disk and volume, and the
domain) move into a **module**, `modules/vm/`: one description of "a VM", with inputs for what can differ (name, host
name, network, cloud-init text, image, memory, vCPUs, disk size) and outputs for what the rest of the code needs (its
name and address). The root module (this folder) shrinks to the network and one `module "web"` block with `for_each`.
Unit 5 ended with its VMs destroyed, so episode 27 first builds unit 5's code again, in your new folder (`before/`:
unit 5's code with this unit's names). Then those running VMs are moved into the module without rebuilding anything: a
`moved` block for each object, and the plan reads `0 to add, 0 to change, 0 to destroy`. The network moves to `10.20.6.0/24` so that it does not clash
with unit 5's. Everything it creates is named `mod-*`.

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code episode has a
start set: the files with gaps (`TYPE HERE` lines) that you fill, and every ready-made file the
episode needs. It also holds the finished files (`episodes/epNN/done`) and the typed lines
(`episodes/epNN/answers`). A gap is a line `# TYPE HERE (n): what to type`: you type the lines
under it and delete the marker line; compare with `diff` against the finished file.

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/06-modules
mkdir -p ~/mod && cd ~/mod
# your key pair from episode 03, carried from unit 5: one key pair for the course
cp ~/fleet/lab_key ~/fleet/lab_key.pub .
cp -r $LAB/before/. .                         # unit 5's code, with this unit's names
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`): it holds
every file the earlier episodes built, so you continue from a known state. (The VMs of step 1
below must exist for the `moved` episode to have anything to move: apply `before/` first if
you start there.) The commands below run in your own folder.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands.

| Episode | Start set | You type |
|---|---|---|
| 27 | `ep27` | the module's input `name` and output `ip` (`modules/vm/`) |
| 28 | `ep28` | the `module "web"` block in `main.tf` |
| 29 | `ep29` | the first `moved` block |
| 30 | `ep30` | the practice task; `check.sh` comes ready-made |

The finished state is the same as `episodes/ep29/done/`, except that `moved.tf` is called
`moved.tf.example` in this folder, so that you can read the plan without it first.
`tests/skeleton.sh` proves that every start set plus its answers equals `done`.

What changed from unit 5: `modules/vm/` is new (`versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`); `main.tf`
has a `module "web"` block instead of the VM blocks; `outputs.tf` reads each copy's `ip`; `moved.tf.example` holds the
eight `moved` blocks; `before/` is unit 5's code, the starting point you apply first and then refactor in the same
folder; `pinned/` shows a module taken from git at a tag; `tests/` and `check.sh` are new versions.

Before you start: from units 1 to 5 you have OpenTofu and libvirt, your user in the `libvirt` and `kvm` groups, the
Ubuntu cloud image from episode 3, Ansible (unit 4), `jq` (unit 5), and your folder `~/fleet` with your key pair from
episode 03. Nothing of unit 5 is running: unit 5 ended with `./cleanup.sh` (`virsh -c qemu:///system list --all` shows
no `fleet-*` VM). 4 GiB of free memory (two 1 GiB VMs, and the 2 GiB `jump` VM of the practice task), 5 GiB free under
`/var/lib/libvirt`, and `10.20.6.0/24` is free: `ip -4 route` must not show `10.20.6.0`.

What carries over from unit 5: your key pair, copied from `~/fleet` above, and unit 5's code, which `before/` holds with
this unit's names (`mod-*`, `10.20.6.0/24`). Lost `~/fleet`? `bash ~/iac-labs/solutions/05-many-machines/catch-up.sh`
makes it again.

```sh
# 1. Episode 27 starts here: unit 5's code (copied above), built again. Two real VMs, so
#    that there is something to refactor. This folder keeps its state for the whole unit.
tofu init
# type yes: Plan: 9 to add (the network, and 4 objects for each of web-1 and web-2)
tofu apply
tofu output web_ips
source vm.sh
ip=$(tofu output -json web_ips | jq -r '.["web-1"]')
vm uptime -s                                  # when web-1 booted: remember this time

# 2. Then, still in episode 27: the module itself, in the same folder. Copy its start set
#    over the files (the root .tf files are the same flat code, the state stays), type
#    into its two gaps (the input name, the output ip), delete the marker lines. Type
#    them before the init below: with the output ip still empty, init stops at
#    "Error: Missing required argument ... The argument "value" is required".
cp -r $LAB/episodes/ep27/start/. .
tofu -chdir=modules/vm init -backend=false    # a module can be checked on its own
tofu -chdir=modules/vm validate               # Success! The configuration is valid.

# Episode 28: the call. Copy its start set (the module is finished in it), type the
# module "web" block into main.tf, delete the marker line. Type it first: with the block
# still empty, validate says "The argument "source" is required" instead of the planned error.
cp -r $LAB/episodes/ep28/start/. .
tofu validate                                 # Error: Module not installed (planned)
# "Initializing modules... - web in modules/vm": a module needs init too
tofu init
tofu validate   # on your own
tofu test                                     # on your own: plan-only checks, nothing is created
# Plan: 8 to add, 0 to change, 8 to destroy: the VMs look new. Do not apply!
tofu plan

# 3. Episode 29: tell OpenTofu the objects only moved. Copy the start set (moved.tf with its first block
#    left for you), type the first moved block, delete the marker line.
cp -r $LAB/episodes/ep29/start/. .
# a new terminal: the helper and web-1's address again (the state still has them)
source vm.sh
ip=$(tofu output -json web_ips | jq -r '.["web-1"]')
diff $LAB/episodes/ep29/done/moved.tf moved.tf   # no output: yours is the finished file
# each object "has moved to module.web[...]", and 0 to add, 0 to change, 0 to destroy
tofu plan
# type yes: the state is updated, no VM is touched
tofu apply
# the addresses now start with module.web["web-1"].
tofu state list
# the same time as before: web-1 did not reboot
vm uptime -s

# 4. Configure and check, as in unit 5.
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)
./verify.sh                                   # RESULT: PASS

# 5. The module from git, at a tag. pinned/ only downloads it and checks it: nothing is
#    built.
cd pinned
# Downloading git::https://... for web: the files as they are at the tag
tofu init
tofu validate
cd ..
```

```sh
# 6. Episode 28 (the version range and the root pin): moving a pin on purpose. bump/ is a tiny folder that holds only a provider pin
#    (0.9.8, one release behind the labs): nothing is built, only tofu init runs.
cp -r $LAB/bump .
cd bump
# Installing dmacvicar/libvirt v0.9.8; the lock file .terraform.lock.hcl is written
tofu init
cp .terraform.lock.hcl lock-before.hcl
sed -i 's/"0.9.8"/"0.9.9"/' versions.tf       # the on-purpose bump: edit the pin
# Error: Failed to resolve provider packages: locked provider ... 0.9.8 does not match
# configured version constraint 0.9.9; must use tofu init -upgrade to allow selection of
# new versions
tofu init
# Installing dmacvicar/libvirt v0.9.9; the lock file is rewritten
tofu init -upgrade
# the lock file in git says exactly what changed: the version line and the hashes
diff lock-before.hcl .terraform.lock.hcl
cd ..
```

The pin in `versions.tf` says what you accept, and `.terraform.lock.hcl` records what was
installed (version and checksums). `tofu init` never moves a locked provider by itself;
`tofu init -upgrade` does, within the pin. A real project changes the pin on purpose,
runs `tofu init -upgrade`, reads `git diff .terraform.lock.hcl`, re-runs its plan and its
tests, and only then commits the new lock file. The labs ship no lock file, so each
learner's first `tofu init` writes one; a team commits it.

In the lab the module is local: `source = "./modules/vm"`. A team that shares a module keeps it in a git repository
and names a tag in `?ref=`: the code then gets the module as it was at that tag, and a later change to the module
cannot reach it until the ref is changed on purpose. `pinned/main.tf` is such a source (`git::` says it is a git
repository, `//` splits the repository from the folder inside it, `?ref=vm-v1.0.0` is the tag).

### Episode 30: the practice

First copy the start set, before you change anything: `cp -r $LAB/episodes/ep30/start/. .` (it brings `check.sh`).
The practice task: add one more machine, `jump`, from the module, with 2048 MiB of memory (a second module block in
`main.tf`, not a copy of the VM blocks), and add an output `hostname` to the module (`modules/vm/outputs.tf`) that
the root module prints as the output `jump_hostname`. Apply it.
A worked solution is in `$LAB/../../solutions/06-modules/` at the top of this repo: try the task first.

```sh
./check.sh                                    # the practice check: RESULT: PASS
./check.sh --hint 1                           # stuck for 15 minutes: open hint 1
# the unit ends: the code stays, the machines go; unit 7 builds its own from code
# type yes: web-1, web-2, jump and the network
tofu destroy
rm ansible/inventory.ini                      # generated files
rm -r pinned/.terraform pinned/.terraform.lock.hcl
rm -r bump                                    # the throwaway folder of step 6
virsh -c qemu:///system list --all            # no mod-* VMs
virsh -c qemu:///system vol-list default      # no mod-* volumes
virsh -c qemu:///system net-list --all        # no mod-net
```

**Stuck for 15 minutes on the practice?** Open hint 1 (`./check.sh --hint 1`, or
`$LAB/../../solutions/06-modules/HINTS.md`); open hint 2 and then hint 3 only if you are still stuck.
`check.sh` prints one `hint:` line under every check that fails, saying what it tested.

**Something went wrong and you want a clean slate?** `./cleanup.sh` (it asks for `yes`; or
`./cleanup.sh --yes`): destroys what OpenTofu knows, removes the objects of this unit that are
still left in libvirt, by exact name (`mod-web-1` to `mod-web-4`, their disks and
`mod-net`; it prints the list first and asks), removes the generated files, and prints the leftover check. It never touches
the Ubuntu base image or your `lab_key`.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

**Serial console.** Every VM has one: `virsh -c qemu:///system console mod-web-1` shows the
boot and the login prompt (leave with `Ctrl+]`). Use it when a VM does not come up and ssh
does not answer; `cloud-init status --long` and `/var/log/cloud-init-output.log` on the VM
say what the first boot did.

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation: modules](https://opentofu.org/docs/language/modules/), [the moved block](https://opentofu.org/docs/language/modules/develop/refactoring/).

| Episode | Seen, not taught |
|---|---|
| 27 | the module's `main.tf` (read as a `diff`); its `cloud-init.yaml` |
| 28 | the `Module not installed` error (planned, named) |
| 29 | the `pinned/` folder; `tofu state list` addresses; the lock-file diff (named in ep 28) |

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `cloud-init.yaml` | a password, or `sudo` limited to named commands |
| host-key checking off, host keys not kept | `vm.sh`, `inventory.tftpl` | keep checking on and keep `known_hosts` |
| a key without a passphrase | your key pair from episode 03 | a passphrase and an agent |

`tests/shortcuts.sh` checks that every such line carries a `LAB SHORTCUT:` comment.

Make a new `inventory.ini` after every `tofu apply` that adds or removes a web server.
`tofu init` is needed again whenever a module block is added or its `source` changes ("Module not installed").
The module has no `provider` block: the root module's `versions.tf` holds the one `provider "libvirt"` block, and every
module in the tree uses it.
The state never moves: the refactor happens in the folder that applied unit 5's code, so its
`terraform.tfstate` already records the two VMs. The `moved` blocks only tell OpenTofu that each
object now has a new address; they are the supported way to rename or re-home an object, and
`tofu state mv` is the command that does the same by hand (it is not needed here).
`moved.tf` may stay for good: it does nothing once the objects have moved.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine mod-web-1 --nvram`.
