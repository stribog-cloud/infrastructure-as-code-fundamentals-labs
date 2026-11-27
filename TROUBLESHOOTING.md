# Troubleshooting

Short answers to the problems learners hit most. Work from the top: the first section
catches most of them before a lab even starts.

Every command here is typed in a terminal on your own computer, not inside a lab VM,
unless the text says "inside the VM".

## 1. Run the host check again

```sh
bash setup/host-check.sh
```

It is read-only and asks for no password. Each FAIL row says what is wrong and how to
fix it. The same fixes, a little longer:

| Row | It means | What to do |
|---|---|---|
| 1 system | Not x86-64, not Ubuntu 26.04, or your user is not in the `sudo` group | The labs are shown on Ubuntu 26.04 on a 64-bit Intel or AMD computer. Other systems are not covered. |
| 2 virtualisation | The CPU's virtualisation is off | Switch on Intel VT-x or AMD-V in the firmware (BIOS) settings, then reboot. |
| 3 /dev/kvm | KVM is missing | Fix row 2 first, then reboot. Inside a cloud VM it needs nested virtualisation. |
| 4 names | `cloud-images.ubuntu.com` does not resolve | Check your internet connection and DNS. |
| 5 memory, disk | Less than 10 GiB of memory available, or less than 25 GiB free in `/var/lib` | Close the browser tabs and apps you do not need, or free disk space. The labs stop with an out-of-memory error without the margin. |
| 6 docker | Docker is on, and it sets the firewall's FORWARD policy to DROP | See section 5. |
| 7 ufw | Ubuntu's firewall is on and blocks the lab networks | See section 5. |
| 8 networks | Another network on your computer uses an address range the labs use | Disconnect the VPN or other network while you do the labs, or ask for help. |

Rows 6 and 7 can read the firewall only as root. They use `sudo -n`, which never asks
for a password. If the row says it cannot read the firewall, run `sudo -v` (it asks for
your password once), then run the host check again within a few minutes.

## 2. The VM has no address

The lab waits for the VM's address and gives up after two minutes with "no address for
..." (or `tofu apply` hangs at "wait_for_ip"). Look at what libvirt knows:

```sh
virsh -c qemu:///system list --all              # is the VM running?
virsh -c qemu:///system domifaddr first-vm-web  # its address (use your VM's name)
virsh -c qemu:///system net-list --all          # is the network active?
virsh -c qemu:///system net-dhcp-leases default # every lease on a network
```

Replace `first-vm-web` with the VM's name from `virsh ... list --all`, and `default`
with the network's name (unit 2 on: `net-list --all` shows it).

- The VM is running but `domifaddr` prints nothing: the VM boots, but nothing answers
  its DHCP request. The usual cause is a firewall on your computer: see section 5.
  Another cause is a network that is not active:
  `virsh -c qemu:///system net-start NAME`.
- The VM is not running: look at the end of `tofu apply`'s output, and at
  `sudo tail /var/log/libvirt/qemu/VMNAME.log`.
- Permission denied on `/dev/kvm` or on libvirt: you have not logged out and in since
  `setup/02-install.sh`. Log out and back in, then run `id -nG`. It must list `libvirt`
  and `kvm`.

## 3. See what the VM is doing: the serial console

When ssh does not answer, the VM's own screen shows why. A serial console is the VM's
text screen, in your terminal:

```sh
virsh -c qemu:///system console first-vm-web
```

Press Enter once to see the login prompt. You will see the boot messages and, near the
end, cloud-init's own lines. There is no password for the lab user, so you can only
watch: you log in with ssh.

**To leave the console, press Ctrl and `]` together.** (Ctrl+C and `exit` do not leave
it: they go to the VM.)

If it prints `error: ... no console`, the VM has no console device. Then use the VM's
graphical screen instead: `virsh -c qemu:///system screenshot first-vm-web /tmp/vm.png`
saves a picture of it.

## 4. cloud-init: did my settings run?

cloud-init is the part of the VM that reads your `cloud-init.yaml` on its first boot:
creates the user, installs packages, writes files. Inside the VM (ssh in first, see the
lab's README for the command):

```sh
cloud-init status --long          # "status: done", or "error" with the reason
sudo less /var/log/cloud-init-output.log    # what the commands printed (apt, runcmd)
sudo less /var/log/cloud-init.log           # cloud-init's own step-by-step log
sudo cloud-init schema --system   # is the user-data well-formed?
```

On your own computer, before you apply, check a file:

```sh
cloud-init schema --config-file cloud-init.yaml    # "Valid schema cloud-init.yaml"
```

`status: error` with a "recoverable error" is normal when a package could not be
downloaded: the usual cause is no internet in the VM (section 5).

## 5. The VM has an address but no internet (nginx is missing)

Signs: `verify.sh` fails on "nginx is active", or `cloud-init status` inside the VM says
`error`, and `/var/log/cloud-init-output.log` has "Temporary failure resolving" or
"Could not connect". Another firewall tool on your computer is in the way. The lab's
VMs sit behind libvirt's NAT: your computer forwards their traffic, and Docker's and
ufw's rules can refuse to.

Test it: inside the VM, `curl -sI --max-time 10 https://cloud-images.ubuntu.com`. It
must print `HTTP/2 200` or a redirect.

**Docker** sets the FORWARD policy to DROP when it starts (Docker's own documentation,
"Docker with iptables"). Fix, until you reboot:

```sh
sudo iptables -I DOCKER-USER -i virbr+ -j ACCEPT
sudo iptables -I DOCKER-USER -o virbr+ -j ACCEPT
```

Fix, for good: add `"ip-forward-no-drop": true` to `/etc/docker/daemon.json` (keep the
other keys in the file), then run:

```sh
sudo systemctl restart docker
sudo iptables -P FORWARD ACCEPT
```

**ufw** (Ubuntu's firewall) blocks what a VM needs from your computer: DHCP and DNS
from the lab network, and forwarding. Fix:

```sh
sudo ufw allow from 10.20.0.0/16
sudo ufw allow from 192.168.122.0/24
sudo ufw route allow from 10.20.0.0/16
sudo ufw route allow from 192.168.122.0/24
sudo ufw route allow to 10.20.0.0/16
sudo ufw route allow to 192.168.122.0/24
```

Or switch ufw off while you do the labs: `sudo ufw disable`, and `sudo ufw enable`
after.
Then destroy and apply the lab again (section 6), so the VM asks for an address afresh.

## 6. Clean up a half-built lab

From the lab's folder, `tofu destroy` removes everything the lab made, even when the
apply stopped half way: every object carries the lab's name as a prefix. Then check:

```sh
tofu destroy                                   # type yes
virsh -c qemu:///system list --all             # none of the lab's VMs
virsh -c qemu:///system net-list --all         # none of the lab's networks
virsh -c qemu:///system vol-list default       # none of the lab's volumes
```

If `tofu destroy` itself fails, or you deleted the lab's folder or its
`terraform.tfstate` file, OpenTofu no longer knows its objects. Remove them by hand, by the lab's prefix
(`first-vm`, `net`, `golden`, ...; use the name `list` shows):

```sh
virsh -c qemu:///system destroy NAME           # stop a running VM (not a delete)
virsh -c qemu:///system undefine NAME --nvram  # remove the VM
virsh -c qemu:///system vol-delete NAME-disk.qcow2 --pool default
virsh -c qemu:///system net-destroy NETWORK
virsh -c qemu:///system net-undefine NETWORK
```

Never delete the Ubuntu image (`ubuntu-26.04-server-cloudimg-amd64.img`) or the golden
images you built yourself in `/var/lib/libvirt/images`: the labs start from them.

## 7. "Unsupported OpenTofu Core version" or a Packer version error

The labs ask for exactly OpenTofu 1.13.10 and Packer 1.16.3. `setup/02-install.sh`
installs those and holds them, so that `apt upgrade` leaves them alone. Check:

```sh
tofu version             # OpenTofu v1.13.10
packer version           # Packer v1.16.3
apt-mark showhold        # packer and tofu
```

If a version is wrong (you installed OpenTofu another way, or released the hold), run
`bash setup/02-install.sh` again: it puts back the exact versions and the hold.

## 8. Where to ask

Open an issue in the labs repository, with the lab's name, the command you ran, and the
text of the error (copy it; do not send a photo):
<https://github.com/stribog-cloud/infrastructure-as-code-fundamentals-labs/issues>

Add the output of `bash setup/host-check.sh` and `tofu version`. They answer the first
three questions anyone would ask. Do not paste keys, passwords or the contents of
`store/.env`.
