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
fix it. A WARN row passes: it is a note (row 8, when a lab's objects exist). The same
fixes, a little longer:

| Row | It means | What to do |
|---|---|---|
| 1 system | Not x86-64, not Ubuntu 26.04, or your user is not in the `sudo` group | The labs are shown on Ubuntu 26.04 on a 64-bit Intel or AMD computer. Other systems are not covered. |
| 2 virtualisation | The CPU's virtualisation is off | Switch on Intel VT-x or AMD-V in the firmware (BIOS) settings, then reboot. |
| 3 KVM | `/dev/kvm`, the door through which Linux runs VMs, is missing | Fix row 2 first, then reboot. Inside a cloud VM it needs nested virtualisation. |
| 4 names | `cloud-images.ubuntu.com` does not resolve | Check your internet connection and DNS. |
| 5 memory, cpus, disk | Less than 10 GiB of memory available, fewer than 4 processor cores, less than 25 GiB free in `/var/lib`, or less than 8 GiB free in your home folder | Close the browser tabs and apps you do not need, or free disk space. The labs stop with an out-of-memory error without the margin. |
| 6 docker | Docker set the firewall's FORWARD policy to DROP, and libvirt uses nftables | See section 5. |
| 7 ufw | Ubuntu's firewall is on, libvirt uses nftables, and ufw has no rules for the labs | See section 5. |
| 8 networks | FAIL: another network on your computer uses an address range the labs use. WARN: a VM, disk, network or pool has the exact name of a lab's object | FAIL: disconnect the VPN or other network while you do the labs, or ask for help. WARN: expected while you do that lab (the row names it): it is your own work. For a clean start, see the list with `bash labs/<unit>/cleanup.sh --list`, then run `./cleanup.sh` in that lab's work folder. If the objects are yours, not the course's, rename them (the lab's `cleanup.sh` removes objects by these names). |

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

**To leave the console, press Ctrl and `]` together.** Ctrl+C does not leave it: it goes
to the VM. (If your keyboard cannot type `]` with Ctrl, close the terminal tab. The VM
keeps running.)

virsh itself prints "Escape character is ^] (Ctrl + ])" when the console opens. If the
console answers `error: internal error: cannot find character device <null>`,
the VM was made without a console device. Then take a
picture of the VM's graphical screen instead:
`virsh -c qemu:///system screenshot first-vm-web /tmp/vm.png`.

## 4. cloud-init: did my settings run?

cloud-init is the part of the VM that reads your `cloud-init.yaml` on its first boot:
creates the user, installs packages, writes files. Inside the VM (ssh in first, see the
lab's README for the command):

```sh
cloud-init status --long          # "status: done", or "error" with the reason
sudo tail -n 40 /var/log/cloud-init-output.log    # what the commands printed (apt, runcmd)
sudo tail -n 40 /var/log/cloud-init.log           # cloud-init's own step-by-step log
sudo cloud-init schema --system   # is the user-data well-formed?
```

From your own computer, put `vm` in front of the same command (`source vm.sh` first, with
the VM's address in `$ip`): `vm sudo tail -n 40 /var/log/cloud-init-output.log`. That ssh
has no terminal, so a pager such as `less` does not work there; `tail` prints and returns.

On your own computer, before you apply, check a file:

```sh
cloud-init schema --config-file cloud-init.yaml    # "Valid schema cloud-init.yaml"
```

`cloud-init schema` prints `WARNING` lines (`insufficient permissions`, `Permission
denied`) about system files only an administrator can read. They are not about your
file and you can ignore them: read the last line.

`status: error` with a "recoverable error" is normal when a package could not be
downloaded: the usual cause is no internet in the VM (section 5).

## 5. The VM has an address but no internet (nginx is missing)

Signs: `verify.sh` fails on "nginx is active", or `cloud-init status` inside the VM says
`error`, and `/var/log/cloud-init-output.log` has "Temporary failure resolving" or
"Could not connect". Another firewall tool on your computer is in the way. The lab's
VMs sit behind libvirt's NAT: your computer forwards their traffic, and Docker's and
ufw's rules can refuse to.

Test it: inside the VM, `curl -sI --max-time 10 https://cloud-images.ubuntu.com`. It
must print a line that starts with `HTTP/`. Nothing at all means no internet.

**Docker**: when it starts while IP forwarding is still off, it switches forwarding on
and sets the firewall's FORWARD policy to DROP (Docker's own documentation, "Docker
with iptables"). With libvirt's default firewall rules this does no harm: they sit in
the same chain and let the lab networks through. It cuts the VMs off when libvirt uses
nftables (`firewall_backend = "nftables"` in `/etc/libvirt/network.conf`), because then
libvirt's rules are in a separate table that Docker's DROP overrules. Look:
`sudo iptables -S FORWARD | head -n 1` prints `-P FORWARD DROP`, and `sudo nft list
tables` lists `libvirt_network`. Fix (these two rules let only the lab bridges through
Docker's DROP, nothing else; `virbr+` means every libvirt bridge):

```sh
sudo iptables -I DOCKER-USER -i virbr+ -j ACCEPT
sudo iptables -I DOCKER-USER -o virbr+ -j ACCEPT
```

They last until you reboot. Run the two lines again after a reboot: `setup/host-check.sh`
row 6 tells you when that is needed. Keep Docker's other firewall settings as they are.

**ufw** (Ubuntu's firewall) has the same story. With libvirt's default firewall rules
the lab works with ufw on. When libvirt uses nftables, ufw's rules (deny incoming, deny
routed) still apply on top of libvirt's: the VM's DHCP and DNS requests are refused, so
`virsh ... domifaddr` stays empty, and its forwarded traffic is refused too. Look:
`sudo ufw status verbose`. Fix (`virbr+` means every libvirt bridge, whatever its
number):

```sh
sudo ufw allow in on virbr+
sudo ufw route allow in on virbr+
sudo ufw route allow out on virbr+
```

Keep ufw on: these three rules open only the lab bridges, nothing else.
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
`terraform.tfstate` file, OpenTofu no longer knows its objects. Remove them by hand,
by the lab's prefix (`first-vm`, `net`, `golden`, ...; use the name `list` shows):

```sh
virsh -c qemu:///system destroy NAME           # stop a running VM (not a delete)
virsh -c qemu:///system undefine NAME --nvram  # remove the VM
virsh -c qemu:///system vol-delete NAME-disk.qcow2 --pool default
virsh -c qemu:///system net-destroy NETWORK
virsh -c qemu:///system net-undefine NETWORK
```

Never delete the Ubuntu image (`ubuntu-26.04-cloudimg-20261108.img`) or the golden
images you built yourself in `/var/lib/libvirt/images`: the labs start from them.

Each lab's `./cleanup.sh` does all of this for you, by the lab's exact names: it prints
the list, marks what OpenTofu's state does not know, and asks. `./cleanup.sh --yes`
does not ask, but stops, deleting nothing, when an object of the list is not in the
state: after a stopped run or a deleted state file, run `./cleanup.sh` and type `yes`.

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

## 8. The errors the course shows, and what each means

Each of these is a planned error: an episode makes it on purpose, shows the message and
fixes it. If you meet it without meaning to, this is the fix.

| Message (the first line) | Where you meet it | What it means | The fix |
|---|---|---|---|
| `Cloud config schema errors: ... not valid YAML` | `cloud-init schema`, unit 1 | an indent in `cloud-init.yaml` is wrong (two spaces per level) | line the keys up, run `cloud-init schema --config-file cloud-init.yaml` again |
| `Error: Resource instance cannot be destroyed` | `tofu destroy`, unit 3 | a `prevent_destroy` line protects the data volume | delete that line (a real data volume keeps it), then destroy |
| `No inventory was parsed, only implicit localhost is available` | `ansible-playbook`, unit 4 | Ansible does not know which machines to use | `ansible-playbook -i inventory.ini site.yml` |
| `Error: Invalid value for variable` | `tofu plan`, unit 5 | a `validation` rule of the variable refuses your value | give a value the rule's message allows, then plan again |
| `Error: Module not installed` | `tofu validate`, unit 6 | a new `module` block needs its code fetched | `tofu init` |
| `Error: No valid credential sources found` | `tofu plan`, unit 7 | this terminal has no keys for the state store | `source store/.env`, then plan again |
| `decryption failed for all provided methods` | `tofu plan`, unit 7 | the state passphrase is wrong | `source store/.env` (it sets `TF_VAR_state_passphrase`) |
| `Backend initialization required` | `tofu plan`, units 7 to 10 | the backend block changed or is new | `tofu init` (add `-migrate-state` to move existing state) |
| `Output directory 'output-1' already exists` | `packer build`, unit 8 | Packer never writes over an earlier build | build a new version: `-var version=2` |
| `Test assertion failed` | `tofu test`, unit 9 | a check in a `.tftest.hcl` file is false: the code or the check is wrong | read the assertion's `error_message`, fix the code, run the test again |
| `no pg_hba.conf entry for host` | `psql` on a web server, unit 10 | the database does not list this machine as allowed | run the playbook again after the inventory is rebuilt |

## 9. Errors from a typing slip or a slow start

Not planned by any episode: these come from a missed brace, a busy network or a VM that
is still booting. The exact wording can differ a little between versions; the first
words are the ones to look for. To find a typing slip, compare your file with the
episode's finished one: `diff $LAB/episodes/epNN/done/main.tf main.tf` (any file name;
`$LAB` is the unit's folder in your clone, as in the unit's README).

| Message (the first words) | Where you meet it | What it means | The fix |
|---|---|---|---|
| `Error: Argument or block definition required`, `Unclosed configuration block`, `Missing newline after argument`, `Invalid character` | `tofu validate`, `tofu init` or `tofu plan`, after you typed a gap | a brace, a bracket, a quote or a comma is missing or extra; the message names the file and the line | look at that line and the one above; every `{` needs its `}`; then `tofu validate` again |
| `Error: Missing required argument` (`The argument "value"` or `"source" is required`) | `tofu init` or `tofu validate`, right after you copied a start set | a gap inside a block (an `output`, a `module`, a `moved` block, a test's `assert`) is still empty: the frame is there, the lines are not | type the gap's lines first (its `names:` and `shape:` lines say what), delete the marker and hints, then run the command again |
| `Error: Unsupported argument` | `tofu validate` | a setting name is misspelt, or sits in the wrong block | check the name against the gap's hint lines (`names:`, `shape:`) and the `done` file |
| `Failed to query available provider packages`, `could not connect to registry.opentofu.org` | `tofu init` | no internet, or a proxy is in the way | `curl -sI https://registry.opentofu.org` must answer; then `tofu init` again |
| `provider registry.opentofu.org/.../libvirt was not found` | `tofu init` | the provider's `source` is misspelt | `source = "dmacvicar/libvirt"` exactly, then `tofu init` |
| `UNREACHABLE!` with `Permission denied (publickey)` or `Connection timed out` | `ansible ... ping` or `ansible-playbook`, right after `tofu apply` | the VM is still booting: cloud-init has not installed your key yet | wait a minute, run it again; still failing: run Ansible from the `ansible` folder (the key path `../lab_key` is relative to it) |
| `Could not match supplied host pattern, ignoring: web`, or `inventory.ini` is empty | `ansible`, unit 4 and later | the inventory was saved before your template was applied: `tofu output` reads the state, not the file | `tofu apply` again (it changes no VM), then `tofu output -raw ansible_inventory > ansible/inventory.ini` |
| `ansible: command not found` | after `pipx install`, unit 4 | the new `PATH` is not loaded in this terminal | open a new terminal (or log out and back in) after `pipx ensurepath` |
| `--yes deletes only what this lab's state knows, so it stops here` | `./cleanup.sh --yes`, after a stopped apply or a deleted state file | an object in the list is not in OpenTofu's state, so the script cannot tell it is the lab's | read the list; if every object is the lab's, run `./cleanup.sh` and type `yes` |
| `/srv/s3 is there with files in it, and this store did not make it` (or the same for `lab.conf`) | `store/start.sh`, unit 7 and later | a folder or settings file of someone else's is where the store keeps its data; nothing was changed | move it away (`sudo mv /srv/s3 /srv/s3.mine`), then `store/start.sh` again |
| `No value for required variable` | `tofu plan`, units 7 to 10, in a new terminal | this terminal has not loaded the store's settings (the passphrase is one) | `source store/.env`, then plan again |
| `An argument named "enforced" is not expected here` | `tofu plan`, unit 7 | `enforced = true` is outside the `state { }` block | move it inside `state { }` (compare with `episodes/ep33/after/encryption.tf`) |
| a message about an unencrypted state, with `enforced` or no `unencrypted` method | `tofu plan` or `apply`, unit 7 | the edit came before the state was written encrypted: the plain state cannot be read without the fallback | put the `fallback` block and `method "unencrypted"` line back (copy `encryption.tf.migrating`), run `tofu apply -refresh-only`, then make the edit |

## 10. Where to ask

Open an issue in the labs repository, with the lab's name, the command you ran, and the
text of the error (copy it; do not send a photo):
<https://github.com/stribog-cloud/infrastructure-as-code-fundamentals-labs/issues>

Add the output of `bash setup/host-check.sh` and `tofu version`. They answer the first
three questions anyone would ask. Do not paste keys, passwords or the contents of
`store/.env`.
