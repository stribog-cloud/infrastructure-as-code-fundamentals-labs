# Unit 5 lab: many machines from one definition

Starts from unit 4's folder. The copied blocks for `web-1` and `web-2` become one block of each kind, with
`for_each` over a set of names, the variable `web`. Change the set and the fleet grows or shrinks: two VMs, then
four, then two again. Only the VMs whose names come or go are touched; the others and the network stay as they are.
The network moves to `10.20.5.0/24` so that it does not clash with unit 4's. Everything it creates is named `fleet-*`.

What changed from unit 4: `variables.tf` gains the set `web` with a validation rule (1 to 4 names) and loses
`web_2_mac` and `data_disk_gib`; `main.tf` has one `for_each` block of each kind instead of two copies; `network.tf`
loses the reservation for `web-2` (every VM gets its address from the DHCP range); `storage.tf` is gone, and with it
the data disk (every VM of the fleet is the same); `outputs.tf` has one map, `web_ips`, instead of one output per VM;
`vm.sh` gains a name form (`vm web-3 hostname`); `verify.sh` takes no addresses, it walks over `web_ips`;
`check.sh` is the practice check.

Before you start: unit 4's host setup is done (with Ansible), 4 GiB of free memory for four 1 GiB VMs, 5 GiB free
under `/var/lib/libvirt`, and `10.20.5.0/24` is free: `ip -4 route` must not show `10.20.5.0`.
Install `jq`, a small tool that reads JSON (OpenTofu prints outputs as JSON with `-json`):

```sh
sudo apt install -y jq
jq --version
```

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only
tofu init
tofu test                                     # plan-only checks, nothing is created
tofu plan                                     # Plan: 9 to add: the network, and 4 objects for each of web-1 and web-2
tofu apply                                    # type yes
tofu output web_ips                           # a map: { "web-1" = "10.20.5.1xx", "web-2" = ... }
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)

# Grow: four names. -var sets a variable for this one command only; it is not remembered.
tofu plan -var 'web=["web-1","web-2","web-3","web-4"]'     # Plan: 8 to add, 0 to change, 0 to destroy
tofu apply -var 'web=["web-1","web-2","web-3","web-4"]'    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini  # a new inventory: four VMs now
(cd ansible && ansible-playbook -i inventory.ini site.yml)  # web-1 and web-2: changed=0; web-3 and web-4: configured
for ip in $(tofu output -json web_ips | jq -r '.[]'); do curl -s "http://$ip"; done   # four different pages
source vm.sh
vm web-3 hostname                             # the name form of the helper: web-3

# Remove one from the middle: only web-2 would go, the others are not touched. (Plan only, not applied.)
tofu plan -var 'web=["web-1","web-3","web-4"]'             # Plan: 0 to add, 0 to change, 4 to destroy

# Shrink back to two, with a .tfvars file. A file named *.auto.tfvars is read by every plan and apply, without a flag.
echo 'web = ["web-1", "web-2"]' > fleet.auto.tfvars
tofu plan                                     # Plan: 0 to add, 0 to change, 8 to destroy (web-3 and web-4)
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini
./verify.sh                                   # every VM in web_ips: RESULT: PASS

# The validation rule at work: five names are refused before anything is built.
tofu plan -var 'web=["a","b","c","d","e"]'    # Error: Invalid value for variable
```

The practice task: change the fleet to three VMs named `app-1`, `app-2` and `app-3`, through the variable only
(`fleet.auto.tfvars` or the default in `variables.tf`; `main.tf` stays as it is), and change the validation rule so
that it refuses a fourth VM. Apply it, make a new inventory, and run the playbook.

```sh
./check.sh                                    # the practice check: RESULT: PASS
tofu destroy                                  # type yes
rm ansible/inventory.ini fleet.auto.tfvars    # generated or local files
virsh -c qemu:///system list --all            # no fleet-* VMs
virsh -c qemu:///system vol-list default      # no fleet-* volumes
virsh -c qemu:///system net-list --all        # no fleet-net
```

Make a new `inventory.ini` after every `tofu apply` that adds or removes a VM.
`-var` is not remembered: after `tofu apply -var 'web=[...four names...]'`, a plain `tofu plan` plans to go back to
the default (two VMs). Read the plan's last line before you type yes.
Renaming a VM (`web-2` to `www-2`) is a new name: the plan destroys one VM and builds another.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine fleet-web-3 --nvram`.
