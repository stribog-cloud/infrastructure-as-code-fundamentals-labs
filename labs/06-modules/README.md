# Unit 6 lab: one module, every machine

Starts from unit 5's folder. The four blocks that describe a VM (its disk, its cloud-init disk and volume, and the
domain) move into a **module**, `modules/vm/`: one description of "a VM", with inputs for what can differ (name, host
name, network, cloud-init text, image, memory, vCPUs, disk size) and outputs for what the rest of the code needs (its
name and address). The root module (this folder) shrinks to the network and one `module "web"` block with `for_each`.
Then the running VMs of unit 5 are moved into the module without rebuilding anything: a `moved` block for each object,
and the plan reads `0 to add, 0 to change, 0 to destroy`. The network moves to `10.20.6.0/24` so that it does not clash
with unit 5's. Everything it creates is named `mod-*`.

What changed from unit 5: `modules/vm/` is new (`versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`); `main.tf`
has a `module "web"` block instead of the VM blocks; `outputs.tf` reads each copy's `ip`; `moved.tf.example` holds the
eight `moved` blocks; `start/` is unit 5's code, the starting point to apply and then refactor; `pinned/` shows a
module taken from git at a tag; `tests/` and `check.sh` are new versions.

Before you start: unit 5's host setup is done (with Ansible and `jq`), 4 GiB of free memory (two 1 GiB VMs, and the
2 GiB `jump` VM of the practice task), 5 GiB free under `/var/lib/libvirt`, and `10.20.6.0/24` is free:
`ip -4 route` must not show `10.20.6.0`.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only

# 1. The starting point: unit 5's code, applied. Two real VMs, so that there is something to refactor.
cd start
tofu init
tofu apply                                    # type yes: Plan: 9 to add (the network, and 4 objects for each of web-1 and web-2)
tofu output web_ips
cd ..
source vm.sh
ip=$(cd start && tofu output -json web_ips | jq -r '.["web-1"]')
vm uptime -s                                  # when web-1 booted: remember this time

# 2. The refactor. The state, the record of the two VMs, goes with the code to this folder.
mv start/terraform.tfstate .
tofu init                                     # "Initializing modules... - web in modules/vm": a module needs init too
tofu test                                     # plan-only checks, nothing is created
tofu plan                                     # Plan: 8 to add, 0 to change, 8 to destroy: the VMs look new. Do not apply!

# 3. Tell OpenTofu the objects only moved.
cp moved.tf.example moved.tf                  # eight moved blocks: read the file
tofu plan                                     # each object "has moved to module.web[...]", and 0 to add, 0 to change, 0 to destroy
tofu apply                                    # type yes: the state is updated, no VM is touched
tofu state list                               # the addresses now start with module.web["web-1"].
vm uptime -s                                  # the same time as before: web-1 did not reboot

# 4. Configure and check, as in unit 5.
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)
./verify.sh                                   # RESULT: PASS

# 5. The module from git, at a tag. pinned/ only downloads it and checks it: nothing is built.
cd pinned
tofu init                                     # Downloading git::https://... for web: the files as they are at the tag
tofu validate
cd ..
```

In the lab the module is local: `source = "./modules/vm"`. A team that shares a module keeps it in a git repository
and names a tag in `?ref=`: the code then gets the module as it was at that tag, and a later change to the module
cannot reach it until the ref is changed on purpose. `pinned/main.tf` is such a source (`git::` says it is a git
repository, `//` splits the repository from the folder inside it, `?ref=vm-v1.0.0` is the tag).

The practice task: add one more machine, `jump`, from the module, with 2048 MiB of memory (a second module block in
`main.tf`, not a copy of the VM blocks), and add an output `hostname` to the module (`modules/vm/outputs.tf`) that
the root module prints as the output `jump_hostname`. Apply it.

```sh
./check.sh                                    # the practice check: RESULT: PASS
tofu destroy                                  # type yes: web-1, web-2, jump and the network
rm ansible/inventory.ini                      # generated files
rm -r pinned/.terraform pinned/.terraform.lock.hcl
virsh -c qemu:///system list --all            # no mod-* VMs
virsh -c qemu:///system vol-list default      # no mod-* volumes
virsh -c qemu:///system net-list --all        # no mod-net
```

Make a new `inventory.ini` after every `tofu apply` that adds or removes a web server.
`tofu init` is needed again whenever a module block is added or its `source` changes ("Module not installed").
The module has no `provider` block: the root module's `versions.tf` holds the one `provider "libvirt"` block, and every
module in the tree uses it.
After the refactor, `start/` has done its work. Do not apply there again: its state moved to this folder.
`moved.tf` may stay for good: it does nothing once the objects have moved.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine mod-web-1 --nvram`.
