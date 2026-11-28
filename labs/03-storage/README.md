# Unit 3 lab: a data disk that outlives its VM

Carries on from unit 2: the same two VMs on a private network. Adds a second disk to `web-1`: a data disk of its own
(2 GiB), in a storage pool of its own, formatted and mounted at `/data` by cloud-init.
Rebuild `web-1` and the data on the disk is still there. The network moves to
`10.20.3.0/24` so that it does not clash with unit 2's. Everything it creates is named
`storage-*`. This folder is the finished, proven lab.

What changed from unit 2: new `storage.tf` (pool of type `dir`, the data volume);
`web-1` has a second `disks` entry (`vdb`); `cloud-init.yaml` gains `fs_setup` and
`mounts`, for `web-1` only; variable `data_disk_gib`; `verify.sh` checks the disk;
`check.sh` is the practice check.

Before you start: from units 1 and 2 you have OpenTofu and libvirt, your user in the
`libvirt` and `kvm` groups (so you may use `/dev/kvm`), the Ubuntu cloud image from
episode 3, and your folder `~/networks` with your key pair from episode 03. Nothing of
unit 2 is running: unit 2 ended with `tofu destroy` (`virsh -c qemu:///system list
--all` shows no `networks-*` VM). 5 GiB are free under `/var/lib/libvirt`, and
`10.20.3.0/24` is free: `ip -4 route` must not show `10.20.3.0`.

What carries over from unit 2: your key pair, copied from `~/networks` below. The code
of unit 2 comes back in the start set of episode 15, with this unit's names
(`storage-*`, `10.20.3.0/24`), so that it never clashes with unit 2's. Lost
`~/networks`? `bash ~/iac-labs/solutions/02-networks/catch-up.sh` makes it again.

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
every ready-made file the episode needs. Delete a `TYPE HERE` line after you typed its
lines. The finished files are in `episodes/epNN/done`, the typed lines in
`episodes/epNN/answers`.

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/03-storage
mkdir -p ~/storage && cd ~/storage
# your key pair from episode 03, carried from unit 2: one key pair for the course
cp ~/networks/lab_key ~/networks/lab_key.pub .
cp -r $LAB/episodes/ep15/start/. .            # episode 15
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`):
it holds every file the earlier episodes built, so you continue from a known state.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands.

| Episode | Start set | You type |
|---|---|---|
| 15 | `ep15` | the pool and the volume, web-1's second disk, `fs_setup` |
| 16 | `ep16` | one line in the data volume's `lifecycle` block: `ignore_changes` |
| 17 | `ep17` | the `prevent_destroy` line of the planned error (then you delete it again) |
| 18 | `ep18` | the practice task (below); `check.sh` comes ready-made |

## Commands

```sh
# Episode 15: the data disk, in a pool of its own
tofu init
# Plan: 11 to add, 0 to change, 0 to destroy (unit 2: 9; the pool and the volume)
tofu plan
tofu apply                                    # type yes
./verify.sh "$(tofu output -raw web_1_ip)" "$(tofu output -raw web_2_ip)"   # on your own
virsh -c qemu:///system pool-list --all       # storage-data is active
virsh -c qemu:///system vol-list storage-data

ip=$(tofu output -raw web_1_ip); source vm.sh
vm lsblk                                      # vdb is mounted at /data

# Episode 16: the data outlives the VM, and grows. Copy the start set and type its one
# gap (the lifecycle line in storage.tf) first.
cp -r $LAB/episodes/ep16/start/. .
# a new terminal: the helper and web-1's address again
ip=$(tofu output -raw web_1_ip); source vm.sh
# sync: write it to the disk now
vm "echo 'written before the rebuild' | sudo tee /data/proof.txt; sync"

# Rebuild web-1 and its OS disk. The plan must not mention the data volume.
# type yes
tofu apply -replace=libvirt_volume.web_1_disk -replace=libvirt_domain.web_1
ip=$(tofu output -raw web_1_ip)   # on your own
vm cat /data/proof.txt                        # still: written before the rebuild

# Grow the data disk while web-1 runs: first the disk, then the filesystem on it.
# This lab disk holds no database, so a live grow is safe here. With a database on it, stop
# the database first and have a backup (and a restore you have tried).
virsh -c qemu:///system blockresize storage-web-1 vdb 4G
vm sudo resize2fs /dev/vdb
vm df -h /data                                # about 3.9G
# Without `ignore_changes` in storage.tf this plan would show the size change
tofu plan -var data_disk_gib=4                # No changes
```

## Episode 17: the planned error, prevent_destroy

Add `prevent_destroy = true` to the `lifecycle` block of the data volume and run
`tofu destroy`: it stops at the plan with `Error: Resource instance cannot be destroyed`
and nothing is deleted. Then delete the line again and run `tofu plan`: No changes. The fixture is `episodes/ep17/error/` (the broken `storage.tf`,
the real output in `expected.txt`, the fix in `fix.txt`). A real data volume keeps
this line; the lab does not, so that `tofu destroy` and `./cleanup.sh` work.

## Episode 18: the practice

Give `web-2` its own data disk, rebuild it, and grow the disk. First copy the start set,
before you change anything: `cp -r $LAB/episodes/ep18/start/. .` (it brings
`save-before.sh` and `check.sh`).

1. In `storage.tf` add the volume `libvirt_volume.data_2` (1 GiB, the same pool, name
   `storage-web-2-data.qcow2`). In `main.tf` give `web-2` a second disk entry for it
   and set `data_disk = true` for `web-2`.
2. Build `web-2` anew with its disk, with `-replace` as in episode 16 (the VM and its
   OS disk, not the data volumes): a plain `tofu apply` would attach the disk to the
   running VM, and cloud-init formats a disk only on a new OS disk. Read the plan first
   and predict its summary line.
3. On `web-2`: write `/data/proof.txt` and run `sync`. Then run `./save-before.sh`
   (ready-made): it saves in `before.txt` what `check.sh` compares after the rebuild.
4. Rebuild `web-2` and its OS disk only, the same way. Grow its data
   disk to 2 GiB (`blockresize`, then `resize2fs`).
5. `./check.sh`. It fails on an untouched lab, with a hint under every FAIL.

Stuck for 15 minutes: open hint 1 with `./check.sh --hint 1` (or read
`solutions/03-storage/HINTS.md`). A worked solution is in `solutions/03-storage/`: try
the task first.

The unit ends with the VMs, the pool and the data disks destroyed by you: the code in
`~/storage` is what you keep, and unit 4 builds its own machines from code.

```sh
./check.sh                                    # RESULT: PASS
tofu destroy                                  # type yes: the data disks go too
virsh -c qemu:///system list --all            # no storage-web-1, storage-web-2
virsh -c qemu:///system pool-list --all       # no storage-data
```

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation](https://opentofu.org/docs/), [libvirt storage pools](https://libvirt.org/storage.html).

| Episode | Seen, not taught |
|---|---|
| 15 | the template `if` that gives only `web-1` the data disk; `partition: auto` |
| 16 | the `-var` flag on one plan (one sentence; taught in episode 24); the cloud-init log line `Found filesystem match` |
| 17 | none |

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
the objects this unit creates, by their exact names (it prints the list first and asks):
the two VMs and their disks, `storage-net`, the pool `storage-data` with its volume and its folder
`/var/lib/libvirt/images/storage-data` (a pool of that name with another folder is not
this lab's: it is left alone),
deletes `before.txt`, and lists what remains. If `prevent_destroy` is still in
`storage.tf` it removes that line first and says so. It never touches the Ubuntu image
or `lab_key`. By hand: `tofu destroy` (type yes: the data disk goes too).
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

```sh
virsh -c qemu:///system pool-list --all       # no storage-data
virsh -c qemu:///system vol-list default      # no storage-* volumes
virsh -c qemu:///system list --all            # no storage-web-1, storage-web-2
```

Why `sync`: a rebuild switches the old VM off like pulling the plug. A file still
waiting in the VM's memory is lost, a file on the disk is not.
"Survives" means survives the VM, not `tofu destroy`: destroy removes the data disk,
its pool and the pool's folder. `virsh vol-resize` is not for a disk that a running VM
uses; `virsh blockresize` is. If a VM fails to start, an unfinished copy of it can stay
defined: `virsh -c qemu:///system undefine storage-web-1 --nvram`.

## Tests of the lab itself

`tests/skeleton.sh` (start sets plus answers equal the finished files),
`tests/shortcuts.sh` (every shortcut is tagged), `tests/check-negative.sh` (the
practice check tells right from wrong) and `tofu test`.
