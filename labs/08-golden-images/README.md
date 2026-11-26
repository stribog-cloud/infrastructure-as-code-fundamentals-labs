# Unit 8 lab: golden images

Starts from unit 7's folder. Until now every VM started from the plain Ubuntu cloud image, and nginx was installed on
it after it booted. Here **Packer** builds a **golden image** once: the cloud image with nginx already in it. The fleet
starts from that image: the VM module's input `base_image` points at it. Ansible still puts the page in place, and finds
nginx already installed. Everything this lab creates is named `golden-*`; the network is `10.20.8.0/24`.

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
that OpenTofu manages: you remove it yourself at the end.

Before you start: unit 7's host setup (Ansible, `jq`), 3 GiB of free memory (two 1 GiB VMs, or the 2 GiB build VM, and
the store), 15 GiB free under `/var/lib/libvirt` and in this folder (two images and Packer's output, about 2.4 GiB each),
`/dev/kvm` usable by you (`setup/02-install.sh` put you in the `kvm` group), `xorriso` or `mkisofs` (for the build VM's
seed disk), and `10.20.8.0/24` free: `ip -4 route` must not show `10.20.8.0`.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only

# 1. Packer and the image (see packer/README.md for every line).
(cd packer && bash install-packer.sh)         # Packer v1.16.3, and OK: you can use /dev/kvm
cd packer
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
packer init .                                 # the QEMU plugin, version 1.1.8
packer validate -var version=1 .              # The configuration is valid.
packer build -var version=1 .                 # about a minute: boot, Waiting for SSH, nginx, clean, shut down
qemu-img info output-1/golden-ubuntu-26.04-v1.qcow2 | head -n 4
sudo install -m 0644 output-1/golden-ubuntu-26.04-v1.qcow2 /var/lib/libvirt/images/
cd ..

# 2. The store and the backend: the store from unit 7, this unit's key.
store/start.sh
source store/.env                             # the keys, for this terminal: nothing is printed
tofu init                                     # Successfully configured the backend "s3"

# 3. Time it: the plain cloud image (nginx installed at boot) against the golden image. One VM each time.
tofu apply -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-at-boot.yaml \
  -var base_image=/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img
./time-to-page.sh $(tofu output -json web_ips | jq -r '.["web-1"]')
tofu destroy -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-at-boot.yaml \
  -var base_image=/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img
tofu apply -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-baked.yaml
./time-to-page.sh $(tofu output -json web_ips | jq -r '.["web-1"]')
tofu destroy -var 'web=["web-1"]' -var cloud_init_file=timing/cloud-init-baked.yaml

# 4. The fleet from the golden image.
tofu apply                                    # type yes: Plan: 11 to add; the disks start from golden-ubuntu-26.04-v1.qcow2
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)   # Install nginx: ok (already there); the page: changed
./verify.sh                                   # RESULT: PASS
```

Do each timing path a few times, and say the numbers you got. The gain depends on your internet connection (the cloud
image path downloads nginx on every boot). The golden image's other gains do not depend on it: no download at boot,
and every VM starts from the same tested bits.

The practice task: build version 2 of the image with one extra package, `tree`, next to nginx. Add it to the
`apt-get install` line in `packer/ubuntu.pkr.hcl`, build with `-var version=2`, copy it as for v1, change the default of
`base_image` in `variables.tf` to `golden-ubuntu-26.04-v2.qcow2`, then apply (the plan replaces every VM: a new base
means a new disk) and run the playbook again. Version 1 stays as it is.

```sh
./check.sh                                    # the practice check: RESULT: PASS
tofu destroy                                  # type yes: web-1, web-2 and the network
rm ansible/inventory.ini                      # a generated file
sudo rm /var/lib/libvirt/images/golden-ubuntu-26.04-v1.qcow2 /var/lib/libvirt/images/golden-ubuntu-26.04-v2.qcow2
rm -r packer/output-1 packer/output-2         # Packer's own copies
store/stop.sh                                 # the store stops; its data and keys stay for later units
virsh -c qemu:///system list --all            # no golden-* VMs
virsh -c qemu:///system vol-list default      # no golden-* volumes (and no golden-* image files)
virsh -c qemu:///system net-list --all        # no golden-net
```

Every terminal that runs `tofu` needs `source store/.env` first. `store/start.sh` in this folder makes this folder's own
`store/.env`: unit 7's folder keeps its own copy, and only the keys in the newest one work after a restart.
`store/.env` is in `.gitignore`: never commit it, never show it.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine golden-web-1 --nvram`.
