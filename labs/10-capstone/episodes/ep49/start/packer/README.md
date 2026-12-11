# Unit 10: the capstone's golden image (unit 8's template, version 3)

A **golden image** is a disk image with your software already in it. Until now every VM installed nginx on its first
boot. Here Packer installs nginx once, saves the result, and every VM starts from that image.

Unit 10: the package list is a variable (`packages` in `variables.pkr.hcl`: nginx and PostgreSQL), and the build
switches both services off again (`services_off`): every machine gets the same image, and the Ansible roles switch on
what each one runs. The default version is 3 (unit 8 built 1 and 2).

Packer runs QEMU itself, as you, so it needs `/dev/kvm` (the `kvm` group from unit 1's setup) but not libvirt.

## Files

| File | What it is |
|---|---|
| `ubuntu.pkr.hcl` | The template: the QEMU plugin, the source (the machine Packer boots) and the build (what happens inside it) |
| `variables.pkr.hcl` | The inputs: the image version, the packages, the services to switch off, the cloud image and the dated release folder of its checksum list |
| `seed-user-data.pkrtpl` | The cloud-init settings of the build machine: a user for Packer and a throwaway key |
| `check-packer.sh` | Checks that Packer is the locked version (`setup/02-install.sh` installs it) and that you may use `/dev/kvm` |

## Check Packer and KVM

```sh
bash check-packer.sh       # prints: Packer v1.16.3 and OK: you can use /dev/kvm
```

## Build the image

Run these in this folder (`packer/`).

```sh
# the throwaway key Packer logs in with
# LAB SHORTCUT: no passphrase on the build key; a real key has one.
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
# downloads the QEMU plugin, version 1.1.8
packer init .
# The configuration is valid.
packer validate .
# a few minutes (version 3)
packer build .
qemu-img info output-3/golden-ubuntu-26.04-v3.qcow2 | head -n 4
sudo install -m 0644 output-3/golden-ubuntu-26.04-v3.qcow2 /var/lib/libvirt/images/
virsh -c qemu:///system pool-refresh default
```

The install line copies the image to where libvirt's QEMU may read it; the last line makes libvirt read the folder
again, so `virsh -c qemu:///system vol-list default` lists the new image. A new image gets a new version number
(`-var version=4`); an old one is never overwritten. `base_image` in `../variables.tf` already points at version 3.

## If something goes wrong

| What you see | Why, and what to do |
|---|---|
| `You cannot open /dev/kvm yet` | The `kvm` group applies at the next login. `id -nG` should list `kvm`; log out and back in |
| `Output directory 'output-3' already exists` | A build for that version exists. Use a new `-var version=4`, or delete the folder |
| `Waiting for SSH` and nothing else, for ten minutes | The seed disk did not work. Run the build again with `PACKER_LOG=1 packer build ...` and read the log |
| `Permission denied` opening the image when the VM starts | The image was copied without `sudo install -m 0644`: libvirt's QEMU cannot read it |
| `userdel: user packer is currently used by process` in the build log | Expected: the build removes its own user on the way out |
