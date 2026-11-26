# Unit 10 lab: the capstone

Everything from the course in one small system: a load balancer, two web servers and a database, on two networks.

```
you (the host) --> lb 10.20.10.10 (front, NAT) --> web-1, web-2 (back, isolated) --> db 10.20.110.20 (back)
```

- **lb**: nginx, on both networks. The only machine on the front network. It passes every request on to a web server,
  in turn (round-robin).
- **web-1, web-2**: nginx with a page that names the machine. Back network only.
- **db**: PostgreSQL, back network only. It listens on its back address, and `pg_hba.conf` lets in only the web servers.
- **front** (`cap-front`, `10.20.10.0/24`): NAT, as in every unit so far. **back** (`cap-back`, `10.20.110.0/24`):
  isolated. No `forward` line: the machines reach each other and the host, nothing beyond. No internet there, so every
  package comes from the golden image, and Ansible only switches on and configures.

Everything this lab creates is named `cap-*`. The state is in the store from unit 7, under the key
`unit10/terraform.tfstate`.

Starts from unit 8's folder. What changed: `network.tf` has two networks, with two DHCP reservations (unit 2) for the
load balancer and the database; `modules/vm` takes a list of networks (`networks`, one card each, instead of one
`network` name; a VM on one network passes a list of one) and gives DHCP to every card (a cloud-init network config);
the module reports one address per network (`ips`); `main.tf` calls the module three times (`lb`, `web` with
`for_each`, `db`); the Packer template takes the package list as a variable and the image is version 3 (nginx and
PostgreSQL, both installed but switched off); `ansible/` has three roles, `lb`, `web` and `db`; `vm.sh` knows every
machine by name (`vm db <command>`); `check.sh` is the final assessment. The timing from unit 8 is gone.

Before you start: unit 8's setup (Ansible, `jq`, Packer, `/dev/kvm`), about 6 GiB of free memory (four VMs: 1 GiB
each for lb, web-1 and web-2, 2 GiB for db), about 15 GiB free under `/var/lib` (the image, the four disks and Packer's
output), and `10.20.10.0/24` and `10.20.110.0/24` free: `ip -4 route` must show neither.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only

# 1. The golden image, version 3: nginx and PostgreSQL (packer/variables.pkr.hcl), switched off.
cd packer
ssh-keygen -q -t ed25519 -N '' -C packer-build -f build_key
packer init .
packer validate .
packer build .                                # a few minutes
sudo install -m 0644 output-3/golden-ubuntu-26.04-v3.qcow2 /var/lib/libvirt/images/
cd ..

# 2. The store and the backend.
store/start.sh
source store/.env                             # the keys, for this terminal: nothing is printed
tofu init                                     # Successfully configured the backend "s3"
tofu test                                     # 5 passed: tiers, networks, who is where, reservations
tofu plan                                     # Plan: 22 to add (2 networks, 4 machines x 5 objects)

# 3. Build it, configure it.
tofu apply                                    # type yes
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)   # db, then the web servers, then lb
(cd ansible && ansible-playbook -i inventory.ini site.yml)   # again: changed=0 on every machine

# 4. Outside in.
source vm.sh
curl -s http://10.20.10.10; curl -s http://10.20.10.10      # Hello from web-1, then Hello from web-2
vm web-1 psql -h db -U app -d app -c 'select 1'              # (1 row): web-1 reaches the database by name
vm lb psql -h db -U app -d app -c 'select 1'                 # refused: no pg_hba.conf entry for host ...
vm web-1 curl -sI --max-time 5 https://cloud-images.ubuntu.com   # nothing: the back network has no way out
./verify.sh                                   # RESULT: PASS
./check.sh                                    # the final assessment: RESULT: PASS
```

The database password is made by Ansible on its first run and saved in `ansible/db_password` (in `.gitignore`); the
web servers get it in `~/.pgpass`, so `psql` asks for nothing. Never commit it, never show it.

This shows the pattern, not a production database: backups, TLS and monitoring are out of scope.

The practice task: add a third web server through the variable only (`web` in `variables.tf`: add `"web-3"`), apply,
write the inventory again and run the playbook again. The load balancer and `pg_hba.conf` are written from the
inventory, so both take in `web-3` without any other change. `./check.sh` then checks all three in turn.

```sh
tofu destroy                                  # type yes: Destroy complete! Resources: 22 destroyed
rm ansible/inventory.ini ansible/db_password  # generated files
sudo rm /var/lib/libvirt/images/golden-ubuntu-26.04-v3.qcow2
rm -r packer/output-3                         # Packer's own copy
store/stop.sh                                 # the store stops; its data and keys stay
virsh -c qemu:///system list --all            # no cap-* VMs
virsh -c qemu:///system vol-list default      # no cap-* volumes
virsh -c qemu:///system net-list --all        # no cap-front, no cap-back
```

Every terminal that runs `tofu` needs `source store/.env` first. If a VM fails to start, an unfinished copy of it can
stay defined: `virsh -c qemu:///system undefine cap-db --nvram`.
