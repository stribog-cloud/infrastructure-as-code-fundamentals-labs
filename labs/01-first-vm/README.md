# Unit 1 lab: your first VM from code

Builds one Ubuntu 26.04 VM (2 vCPU, 2 GiB memory, 10 GiB disk) with OpenTofu and libvirt/KVM, installs nginx
with cloud-init, checks it, then destroys it. Everything it creates is named `first-vm-*`.

`wait-for-ip.sh` is not run by hand: OpenTofu calls it after the VM starts (see `main.tf`), and it waits
until libvirt reports the VM's address.

Before you start: `bash setup/host-check.sh`, `bash setup/02-install.sh` (then log out and back in) and
`bash setup/03-ubuntu-image.sh`, from the top folder of this repo.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only
tofu init                                     # downloads the libvirt provider
# Plan: 5 to add, 0 to change, 0 to destroy
tofu plan
tofu apply                                    # type yes
./verify.sh "$(tofu output -raw vm_ip)"       # ssh, cloud-init, nginx, the web page
tofu destroy                                  # type yes
virsh -c qemu:///system list --all            # no first-vm-web
# no first-vm-disk.qcow2, no first-vm-init.iso
virsh -c qemu:///system vol-list default
```
