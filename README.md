# Infrastructure as Code, Fundamentals: labs

Lab code for the course "Infrastructure as Code, Fundamentals" by Stribog: OpenTofu with libvirt, QEMU and KVM,
on your own computer.

**Shown on Ubuntu 26.04 LTS** (64-bit Intel or AMD, with hardware virtualisation switched on). Other Linux systems
with KVM and OpenTofu should work, but they are not covered. macOS and Windows are not supported.

## Start here

```sh
bash setup/host-check.sh        # episode 00: five checks, read-only
bash setup/02-install.sh        # episode 02: OpenTofu, QEMU, libvirt; then log out and back in
bash setup/03-ubuntu-image.sh   # episode 03: the Ubuntu 26.04 cloud image, checked against SHA256SUMS
```

## Labs

| Folder | Unit | What you build |
|---|---|---|
| `labs/01-first-vm` | 1, Your first VM from code | One Ubuntu VM with nginx, checked over ssh, then destroyed |
| `labs/02-networks` | 2, Virtual networks | A private NAT network with DHCP and DNS, two VMs on it that reach each other by name, then destroyed |
| `labs/03-storage` | 3, Storage | The same two VMs, with a data disk of its own on `web-1`: rebuild the VM, keep the data, grow the disk, then destroy |
| `labs/04-configuration` | 4, Configuration | The same two VMs, configured by an Ansible role instead of cloud-init: run it twice, the second run changes nothing, then destroy |
| `labs/05-many-machines` | 5, Many machines from one definition | One `for_each` block for a fleet of identical VMs: grow from two to four, shrink back to two by changing the set of names, every VM checked, then destroy |
| `labs/06-modules` | 6, Modules | The VM blocks packaged once as a module, used for every machine: unit 5's running VMs moved into it with `moved` blocks (the plan changes nothing), the module taken from git at a tag, one more machine added from it, then destroyed |
| `labs/07-state` | 7, State | The state moved from a local file to a bucket in an S3-compatible store on your machine, a VM shut down behind OpenTofu's back found by a plan and repaired, a second run refused while the first holds the lock, then destroyed |
| `labs/08-golden-images` | 8, Golden images | A golden image built with Packer (nginx baked in), the fleet started from it with the state in the store, timed against the plain cloud image, then version 2 of the image built and the fleet moved to it, then destroyed |
| `labs/09-environments` | 9, Environments and testing | The same code builds two environments, dev (one small web server) and prod (two bigger ones), each with its own state key in the store, its own network and its own sizes; `tofu test` checks both environments' settings with a mock provider, a deliberate failure is read and fixed, one apply test builds a VM for real and destroys it again, a second dev server is added after its test is changed on purpose, then both environments are destroyed |
| `labs/10-capstone` | 10, Capstone | A load balancer, two web servers and a database (PostgreSQL) on a front NAT network and an isolated back network, built from the course's VM module and a golden image, configured by three Ansible roles; `check.sh` (the final assessment) proves the load balancer alternates between the web servers, the web servers reach the database by name and the load balancer is refused; then destroyed |

Every object a lab creates carries the lab's name as a prefix, and `tofu destroy` removes all of it.
