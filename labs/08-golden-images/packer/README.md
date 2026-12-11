# Unit 8: golden images with Packer

A **golden image** is a disk image with your software already in it. Until now every VM installed nginx on its first
boot. Here Packer installs nginx once, saves the result, and every VM starts from that image.

Packer runs QEMU itself, as you, so it needs `/dev/kvm` (the `kvm` group from unit 1's setup) but not libvirt.

## Files

| File | What it is |
|---|---|
| `ubuntu.pkr.hcl` | The template: the QEMU plugin, the source (the machine Packer boots) and the build (what happens inside it) |
| `variables.pkr.hcl` | The inputs: the image version, the cloud image and its checksum (a dated release), and `ssh_timeout` |
| `seed-user-data.pkrtpl` | The cloud-init settings of the build machine: a user for Packer and a throwaway key |
| `check-packer.sh` | Checks that Packer is the locked version (`setup/02-install.sh` installs it) and that you may use `/dev/kvm` |
| `../time-to-page.sh` | Counts the seconds until a VM's page answers |
| `../timing/` | Two cloud-init files for the timing: nginx installed at boot, and nginx already in the image |

## Check Packer and KVM

```sh
packer version     # Packer v1.16.3: setup/02-install.sh installed it and held it
# the same two checks in one script:
bash check-packer.sh       # prints: Packer v1.16.3 and OK: you can use /dev/kvm
```

## Build the image

Run these in this folder (`packer/`).

```sh
# the throwaway key Packer logs in with
# LAB SHORTCUT: no passphrase on the build key, so the build never stops to ask.
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
# downloads the QEMU plugin, version 1.1.8
packer init .
# The configuration is valid.
packer validate -var version=1 .
packer build -var version=1 .                                 # about a minute
qemu-img info output-1/golden-ubuntu-26.04-v1.qcow2 | head -n 4
sudo install -m 0644 output-1/golden-ubuntu-26.04-v1.qcow2 /var/lib/libvirt/images/
virsh -c qemu:///system pool-refresh default
```

The install line copies the image to where libvirt's QEMU may read it; the last line makes libvirt read the folder
again, so `virsh -c qemu:///system vol-list default` lists the new image. A new image gets a new version number
(`-var version=2`); version 1 is never overwritten.

## Start a VM from it

Give the VM module the image as its `base_image`:

```sh
tofu apply -var base_image=/var/lib/libvirt/images/golden-ubuntu-26.04-v1.qcow2
```

## Time it

Two cloud-init files in `../timing/` differ in one thing: `cloud-init-at-boot.yaml` installs nginx on first boot,
`cloud-init-baked.yaml` does not (nginx is already in the image). Copy one to `cloud-init.yaml`, apply, then:

```sh
../time-to-page.sh $(tofu output -json web_ips | jq -r '.["web-1"]')
```

Do each path a few times and report the median. The gain depends on your internet connection: report your numbers.

## If something goes wrong

| What you see | Why, and what to do |
|---|---|
| `You cannot open /dev/kvm yet` | The `kvm` group applies at the next login. `id -nG` should list `kvm`; log out and back in |
| `Output directory 'output-1' already exists` | A build for that version exists. Use a new `-var version=2`, or delete the folder |
| `Waiting for SSH` and nothing else, for ten minutes | The seed disk did not work. Run the build again with `PACKER_LOG=1 packer build ...` and read the log |
| `Permission denied` opening the image when the VM starts | The image was copied without `sudo install -m 0644`: libvirt's QEMU cannot read it |
| `userdel: user packer is currently used by process` in the build log | Expected: the build removes its own user on the way out |
