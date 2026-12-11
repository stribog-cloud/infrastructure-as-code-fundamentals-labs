# Unit 8 lab: golden images

Carries on from unit 7: the same module, fleet and store. Until now every VM started from the plain Ubuntu cloud image, and nginx was installed on
it after it booted. Here **Packer** builds a **golden image** once: the cloud image with nginx already in it. The fleet
starts from that image: the VM module's input `base_image` points at it. Ansible still puts the page in place, and finds
nginx already installed. Everything this lab creates is named `golden-*`; the network is `10.20.8.0/24`.

This folder is the finished, proven lab.

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code episode has a start set: the files
with gaps (`TYPE HERE` lines) that you fill, and the ready-made files that episode needs. It also holds the finished
files (`episodes/epNN/done`) and the typed lines (`episodes/epNN/answers`).

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/08-golden-images
mkdir -p ~/golden && cd ~/golden
# your key pair from episode 03, carried from unit 7: one key pair for the course
cp ~/state/lab_key ~/state/lab_key.pub .
cp -r $LAB/episodes/ep35/start/. .            # episode 35: the template, with its source to type
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`): it holds every file the earlier
episodes built, so you continue from a known state. A gap is a line `# TYPE HERE (n): what to type` that you replace by
your own lines (delete the marker); compare with `diff $LAB/episodes/ep35/done/packer/ubuntu.pkr.hcl
packer/ubuntu.pkr.hcl` (only what you typed wrong shows).

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands. A file you `source` (the store's keys) holds for that one terminal only: type `source store/.env` again in every terminal that runs `tofu` against the store, as each episode's commands show.

| Episode | Start set | You type |
|---|---|---|
| 35 | `ep35` | the QEMU source of `packer/ubuntu.pkr.hcl` (15 lines) |
| 36 | `ep36` | the first provisioner of the build block (7 lines) |
| 37 | `ep37` | nothing: the OpenTofu code, `ansible/`, `store/`, `verify.sh` come ready-made |
| 38 | `ep38` | the practice task; `check.sh` comes ready-made |

What changed from unit 7: `packer/` (the Packer template, see `packer/README.md`), `timing/` and `time-to-page.sh` (the
timed comparison) are new; `base_image` now defaults to the golden image `golden-ubuntu-26.04-v1.qcow2`; a new
variable `cloud_init_file` (used only by the timing); `backend.tf` is in place from the start, with this unit's own key
`unit8/terraform.tfstate` (each unit keeps its own state); `cloud-init.yaml` has no nginx (it never had: the Ansible
role installs it if it is missing); the module replaces the disk when `base_image` changes (the provider cannot change a
disk's base in place: a `terraform_data` block remembers the image, and `replace_triggered_by` follows it) and the VM
when its disk is replaced, so a new image gives new VMs (two more objects per VM in the plan); `verify.sh` also checks that every disk starts from the image, that the build user is gone and
that every VM has its own machine ID and host key; `check.sh` is the new practice check.

The image is copied into `/var/lib/libvirt/images` with `sudo install -m 0644`, and the module takes its path
(`base_image`), as it took the cloud image's path since unit 1. The image stays a file that Packer made, not an object
that OpenTofu manages: you remove it yourself at the end. libvirt keeps its own list of the files in a pool and reads
the folder again only now and then (after some uploads, such as a cloud-init disk), so a file copied in or removed
behind its back may or may not be in `virsh -c qemu:///system vol-list default`.
`virsh -c qemu:///system pool-refresh default` after each copy and each removal makes the list match the folder.

Before you start: from units 1 to 7 you have OpenTofu, Packer and libvirt (`setup/02-install.sh`), your user in the
`libvirt` and `kvm` groups, the Ubuntu cloud image from episode 3, Ansible (unit 4), `jq` (unit 5), the store's package
and its data (unit 7), and your folder `~/state` with your key pair from episode 03 and the store's keys in
`~/state/store/.env`. Nothing of unit 7 is running: unit 7 ended with `tofu destroy` and `store/stop.sh`
(`virsh -c qemu:///system list --all` shows no `state-*` VM). 3 GiB of free memory (two 1 GiB VMs, or the 2 GiB build VM, and
the store), 15 GiB free under `/var/lib/libvirt` and in this folder (two images and Packer's output, about 2.4 GiB each),
`/dev/kvm` usable by you (`setup/02-install.sh` put you in the `kvm` group), `xorriso` or `mkisofs` (for the build VM's
seed disk), and `10.20.8.0/24` free: `ip -4 route` must not show `10.20.8.0`.

What carries over from unit 7: your key pair (copied above), the store with its keys (episode 37 copies
`~/state/store/.env`: one store, one set of keys for the whole course), and the module code, which the start set of
episode 37 holds with this unit's names (`golden-*`, `10.20.8.0/24`). Lost `~/state`?
`bash ~/iac-labs/solutions/07-state/catch-up.sh` makes it again, with the store's keys.

```sh
# 1. Packer and the image (see packer/README.md for every line). setup/02-install.sh
#    installed Packer 1.16.3 and held it: check it, and check that you may use /dev/kvm.
packer version                                # Packer v1.16.3
test -r /dev/kvm && test -w /dev/kvm && echo "OK: you can use /dev/kvm"
# both checks in one script: bash packer/check-packer.sh
# Episode 35: its start set is already in this folder (the template with the source to type).
cd packer
# LAB SHORTCUT: no passphrase on the build key, so the build never stops to ask.
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
packer init .                                 # the QEMU plugin, version 1.1.8
packer validate -var version=1 .              # The configuration is valid.
# Episode 36: the start set (the build block with its first provisioner left for you).
cd ~/golden && cp -r $LAB/episodes/ep36/start/. . && cd packer
# about a minute: boot, Waiting for SSH, nginx, clean, shut down
packer build -var version=1 .
# planned error: a version is never overwritten; output-1 exists, so Packer refuses
packer build -var version=1 .                 # fix: a new version, -var version=2
qemu-img info output-1/golden-ubuntu-26.04-v1.qcow2 | head -n 4
sudo install -m 0644 output-1/golden-ubuntu-26.04-v1.qcow2 /var/lib/libvirt/images/
# libvirt keeps its own list of the pool's files: make it read the folder again
virsh -c qemu:///system pool-refresh default  # Pool default refreshed
cd ..

# 2. Episode 37: the store and the backend, the store from unit 7, this unit's key. Its start
#    set brings the OpenTofu code, ansible/, store/ and the scripts (it keeps your build_key and image).
cp -r $LAB/episodes/ep37/start/. .
# the store's keys from unit 7: start.sh finds them and keeps them (one store, one key set)
cp ~/state/store/.env store/
store/start.sh
# the keys, for this terminal: nothing is printed
source store/.env
tofu init                                     # Successfully configured the backend "s3"

# 3. Time it: the plain cloud image (nginx installed at boot) against the golden image.
#    One VM each time.
tofu apply -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-at-boot.yaml \
  -var base_image=/var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img
./time-to-page.sh $(tofu output -json web_ips | jq -r '.["web-1"]')
tofu destroy -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-at-boot.yaml \
  -var base_image=/var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img
tofu apply -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-baked.yaml
./time-to-page.sh $(tofu output -json web_ips | jq -r '.["web-1"]')
tofu destroy -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-baked.yaml

# 4. The fleet from the golden image. Episode 37 types nothing: its code came ready-made.
# type yes: Plan: 11 to add; the disks start from golden-ubuntu-26.04-v1.qcow2
tofu apply
tofu output -raw ansible_inventory > ansible/inventory.ini
# Install nginx: ok (already there); the page: changed
(cd ansible && ansible-playbook -i inventory.ini site.yml)
./verify.sh                                   # RESULT: PASS
```

Do each timing path a few times, and say the numbers you got. The gain depends on your internet connection (the cloud
image path downloads nginx on every boot). The golden image's other gains do not depend on it: no download at boot,
and every VM starts from the same tested bits.

## Episode 38: the practice

A new terminal has no keys: type `source store/.env` first (nothing is printed), then copy the start set, before you change anything (it brings `check.sh`):

```sh
source store/.env
cp -r $LAB/episodes/ep38/start/. .
```

The practice task: build version 2 of the image with one extra package, `tree`, next to nginx, and a file in the image
that says which version it is. Add `tree` to the `apt-get install` line in `packer/ubuntu.pkr.hcl`, and add a line to the
provisioner's `inline` list that writes `golden-` and the version into `/etc/golden-release` (Packer's own variable is
`var.version`), build with `-var version=2`, copy it as for v1, change the default of
`base_image` in `variables.tf` to `golden-ubuntu-26.04-v2.qcow2`, then apply (the plan replaces every VM: a new base
means a new disk) and run the playbook again. Version 1 stays as it is.
A worked solution is in
`solutions/08-golden-images/` at the top of your clone (`~/iac-labs`): try the task first.

```sh
./check.sh                                    # the practice check: RESULT: PASS
./check.sh --hint 1                           # stuck for 15 minutes: open hint 1
# the unit ends: the code stays, the machines and images go; unit 9 builds from code
tofu destroy                                  # type yes: web-1, web-2 and the network
rm ansible/inventory.ini                      # a generated file
sudo rm /var/lib/libvirt/images/golden-ubuntu-26.04-v1.qcow2 \
  /var/lib/libvirt/images/golden-ubuntu-26.04-v2.qcow2
virsh -c qemu:///system pool-refresh default  # libvirt's list forgets them too
rm -r packer/output-1 packer/output-2         # Packer's own copies
# the store stops; its data and keys stay: units 9 and 10 use them
store/stop.sh
virsh -c qemu:///system list --all            # no golden-* VMs
# no golden-* volumes (and no golden-* image files)
virsh -c qemu:///system vol-list default
virsh -c qemu:///system net-list --all        # no golden-net
```

Images age (packages get updates, the base image gets a new release), so a real team rebuilds its image on a schedule
and gives every build a new version.

**Stuck for 15 minutes on the practice?** Open hint 1 (`./check.sh --hint 1`, or `solutions/08-golden-images/HINTS.md`);
open hint 2 and then hint 3 only if you are still stuck. `check.sh` prints one `hint:` line under every check that fails,
saying what it tested.

**Something went wrong and you want a clean slate?** `./cleanup.sh` (it asks for `yes`; or `./cleanup.sh --yes`):
destroys what OpenTofu knows (after loading `store/.env`), removes the objects of this unit that are still left in libvirt, by exact
name (`golden-web-1` to `golden-web-4`, their disks and `golden-net`; it prints the list first and asks),
the image files `golden-ubuntu-26.04-v1.qcow2` and `-v2.qcow2` in `/var/lib/libvirt/images`, `packer/output-1`,
`packer/output-2` and `ansible/inventory.ini`,
refreshes the default pool, and prints the leftover check. It never touches the Ubuntu base image, your `lab_key`, or the
store and its data.
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

**Serial console.** Every VM has one: `virsh -c qemu:///system console golden-web-1` shows the boot and the login
prompt (leave with `Ctrl+]`). Use it when a VM does not come up and ssh does not answer.

**When the build waits for ssh.** If `packer build` stops at `Waiting for SSH to become available...` and then times
out, the build machine never created its `packer` user: the seed disk (`cd_label` and `cd_content`) is missing or wrong.
`-var ssh_timeout=60s` makes the wait short while you test.

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [Packer documentation](https://developer.hashicorp.com/packer/docs).

| Episode | Seen, not taught |
|---|---|
| 35 | the pinned plugin block; the Packer licence (one sentence); `packer validate`; `/dev/kvm` |
| 36 | the second provisioner (ready-made); `qemu-img info`; the `output-N` folder |
| 37 | `timing/` files; `time-to-page.sh`; `jq` |

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `cloud-init.yaml`, `timing/` | a password, or `sudo` limited to named commands |
| passwordless `sudo` for the `packer` build user, until the build ends | `packer/seed-user-data.pkrtpl`, the shutdown command | the same removal at the end, and a key that is not reused |
| host-key checking off, host keys not kept | `vm.sh`, `inventory.tftpl` | keep checking on and keep `known_hosts` |
| keys made without a passphrase | your key pair from episode 03, the `ssh-keygen` of the build key above | a passphrase and an agent |
| the state store on plain `http`, the state not encrypted (unit 7's `encryption.tf` is not carried over), no versioning | `store/lib.sh`, `backend.tf` | an encrypted, versioned bucket over `https` |

Every terminal that runs `tofu` needs `source store/.env` first. `store/.env` here is a copy of unit 7's: one store and
one set of keys for the whole course, so `store/start.sh` keeps them (it makes new keys only when `store/.env` is
missing, and then the keys in the other unit folders stop working).
`store/.env` is in `.gitignore`: never commit it, never show it.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine golden-web-1 --nvram`.
