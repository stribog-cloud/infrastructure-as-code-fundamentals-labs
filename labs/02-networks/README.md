# Unit 2 lab: two VMs on a private network

Starts from unit 1's folder. Builds a private virtual network (`10.20.2.0/24`, NAT, its own DHCP and DNS) and puts
two Ubuntu 26.04 VMs on it (1 GiB memory each): `web-1` takes any address from the DHCP range, `web-2` always gets
`10.20.2.10`. Each VM reaches the other by name. Everything it creates is named `networks-*`.

What changed from unit 1: new `network.tf`; `main.tf` holds two copies of the VM blocks (`web_1`, `web_2`) and the
VMs use our network instead of `default`; `wait_for_ip` replaces the wait helper; outputs per VM; memory 1 GiB.

Before you start: unit 1's host setup is done. Check that `10.20.2.0/24` is free: `ip -4 route` must not show
`10.20.2.0`. (libvirt's `default` network uses `192.168.122.0/24`.)

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only
tofu init
tofu test                                     # plan-only checks, nothing is created
tofu plan                                     # Plan: 9 to add, 0 to change, 0 to destroy
tofu apply                                    # type yes
tofu output                                   # web_1_ip, web_2_ip = "10.20.2.10"
./verify.sh "$(tofu output -raw web_1_ip)" "$(tofu output -raw web_2_ip)"
./check.sh                                    # the practice check: RESULT: PASS
virsh -c qemu:///system net-dhcp-leases networks-net
tofu destroy                                  # type yes
virsh -c qemu:///system net-list --all        # no networks-net
virsh -c qemu:///system list --all            # no networks-web-1, networks-web-2
virsh -c qemu:///system vol-list default      # no networks-* volumes
```

The names work inside the VMs, not on your computer: your computer's resolver does not ask libvirt's DNS.
`source vm.sh`, set `ip` to a VM's address, then run `vm getent hosts web-2`.
Changing a network replaces it under running VMs, so define it once.
