# Infrastructure as Code, Fundamentals: labs

Lab code for the course "Infrastructure as Code, Fundamentals" by Stribog: OpenTofu with libvirt, QEMU and KVM,
on your own computer.

**Shown on Ubuntu 26.04 LTS** (64-bit Intel or AMD, with hardware virtualisation switched on). Other Linux systems
with KVM and OpenTofu should work, but they are not covered. macOS and Windows are not supported.

## Start here

```sh
# episode 00: git comes first, because you need it to get this folder
sudo apt install -y git
# clone into ~/iac-labs: every lab README says LAB=~/iac-labs/labs/NN-...
git clone \
  https://github.com/stribog-cloud/infrastructure-as-code-fundamentals-labs.git ~/iac-labs
cd ~/iac-labs

bash setup/host-check.sh        # episode 00: eight checks, read-only, no password
# episode 02: OpenTofu, Packer, QEMU, libvirt and the small tools; then log out and in
bash setup/02-install.sh
# episode 03: the Ubuntu 26.04 cloud image, from a dated release, checked by SHA256
bash setup/03-ubuntu-image.sh
# episode 18 (unit 4): Ansible, with pipx, version locked
bash setup/04-ansible.sh
```

Something failed? Read [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

**One lab shortcut in the setup.** `setup/02-install.sh` adds your user to the `libvirt`
group, so you start VMs without `sudo`. That membership is root-equivalent on this
computer: fine on your own lab computer, wrong on a real server, where a separate admin
account does it. `setup/undo-course-setup.sh` takes it back. Each unit's README lists its
other shortcuts.

**An editor.** The labs ask you to type into files: use `nano` (it is on Ubuntu already):
`nano main.tf` opens a file, `Ctrl+O` then Enter saves, `Ctrl+X` leaves. Any editor that saves
plain text is fine; the course shows `nano`.

**Time.** Plan for about 20 hours in all, with pauses and the practices: about 8.5 hours
of video (each episode is 10 to 12 minutes), and the practice at the end of a unit takes
30 to 90 minutes on its own (the capstone's is the longest).

**Ready to start? Five questions.** Can you, in a terminal: list the files of a folder
(`ls`); go up one folder (`cd ..`); run one command as administrator (`sudo apt update`);
open, change and save a file in `nano`; log in to another machine with `ssh user@host`?
Five yes: you are ready. A no: learn that one first (each takes minutes), then start.

**OpenTofu and Packer are held on purpose.** The labs ask for exactly OpenTofu 1.13.10
and Packer 1.16.3, so `setup/02-install.sh` installs those versions and tells apt to
keep them (`apt-mark hold`). A routine `sudo apt upgrade`, or the desktop's Software
Updater, leaves them alone; without the hold the next patch release would arrive and
every lab would stop at "Unsupported OpenTofu Core version". To move to a newer version
on purpose, change the versions at the top of `setup/02-install.sh` (and in the labs'
`versions.tf` and Packer template), run the script again, and re-run the labs.
`sudo apt-mark unhold tofu packer` lifts the hold by hand.

**The Ubuntu image is pinned too.** `setup/03-ubuntu-image.sh` downloads one dated
build (`release-20261108`) and checks its SHA256, not whatever Ubuntu publishes today.

## Labs

| Folder | Unit | What you build |
|---|---|---|
| `labs/01-first-vm` | 1, Your first VM from code | One Ubuntu VM with nginx, checked over ssh, then destroyed |
| `labs/02-networks` | 2, Virtual networks | A private NAT network with DHCP and DNS, two VMs on it that reach each other by name, then destroyed |
| `labs/03-storage` | 3, Storage | The same two VMs, with a data disk of its own on `web-1`: rebuild the VM, keep the data, grow the disk, then destroy |
| `labs/04-configuration` | 4, Configuration | The same two VMs, configured by an Ansible role instead of cloud-init: run it twice, the second run changes nothing, then destroy |
| `labs/05-many-machines` | 5, Many machines from one definition | One `for_each` block for a fleet of identical VMs: grow from two to four, shrink back to two by changing the set of names, every VM checked, then destroy |
| `labs/06-modules` | 6, Modules | The VM blocks packaged once as a module, used for every machine: unit 5's running VMs moved into it with `moved` blocks (the plan changes nothing), the module taken from git at a tag, one more machine added from it, then destroyed |
| `labs/07-state` | 7, State | The state moved from a local file to a bucket in an S3-compatible store on your machine (the store is set up by `store/start.sh`), the state encrypted by OpenTofu itself with a passphrase, a VM shut down behind OpenTofu's back found by a plan and repaired, a second run refused while the first holds the lock, then destroyed |
| `labs/08-golden-images` | 8, Golden images | A golden image built with Packer (nginx baked in), the fleet started from it with the state in the store, timed against the plain cloud image, then version 2 of the image built and the fleet moved to it, then destroyed |
| `labs/09-environments` | 9, Environments and testing | A workspaces demo (episode 37: one empty network per workspace, its own state key), then the same code builds two environments, dev (one small web server) and prod (two bigger ones), each with its own state key in the store, its own network and its own sizes; `tofu test` checks both environments' settings with a mock provider, a deliberate failure is read and fixed, one apply test builds a VM for real and destroys it again, a second dev server is added after its test is changed on purpose, then both environments are destroyed |
| `labs/10-capstone` | 10, Capstone | A load balancer, two web servers and a database (PostgreSQL) on a front NAT network and an isolated back network, built from the course's VM module and a golden image, configured by three Ansible roles; `check.sh` (the final assessment) proves the load balancer alternates between the web servers, the web servers reach the database by name and the load balancer is refused; then destroyed |

Every object a lab creates carries the lab's name as a prefix, and `tofu destroy` removes all of it.

## Episodes and units

The episodes are numbered 00 to 47. Unit 1 is episodes 00 to 11 (setup and the first VM), unit 2 is 12 to 14, unit 3 is
15 to 17, unit 4 is 18 to 21, unit 5 is 22 to 24, unit 6 is 25 to 28, unit 7 is 29 to 32, unit 8 is 33 to 36,
unit 9 is 37 to 42 and unit 10 is 43 to 47. In each lab folder `episodes/epNN/` holds the start set for an episode
(what the episode starts from), and `README.md` says what you type.

## Worked solutions

`solutions/` has one folder for each unit's practice task, with hints. See [solutions/README.md](solutions/README.md).

## Undo the course setup

When you are done: `bash setup/undo-course-setup.sh` lists what the course installed and removes it after you type
`yes` (`--dry-run` only lists, `--packages` also removes OpenTofu and Packer).
