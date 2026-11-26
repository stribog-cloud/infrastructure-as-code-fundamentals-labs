# Unit 4 lab: configure the VMs with Ansible

Starts from unit 3's folder. nginx and the web page leave cloud-init: an Ansible role does that now. cloud-init keeps
the first-boot work (the user, its key, the data disk). Run the playbook once and nginx is installed on both VMs.
Run it again and it reports `changed=0`: nothing left to change.
The network moves to `10.20.4.0/24` so that it does not clash with unit 3's. Everything it creates is named `config-*`.

What changed from unit 3: `cloud-init.yaml` loses `packages`, `write_files` and `runcmd`; `outputs.tf` gains
`ansible_inventory` (and names the two addresses once, in `locals`); new `inventory.tftpl`; new folder `ansible/`
with `site.yml` and the role `roles/nginx` (`tasks`, `templates`, `handlers`); `verify.sh` also asks Ansible;
`check.sh` is the practice check.

Before you start: unit 1's host setup is done, 5 GiB are free under `/var/lib/libvirt`, and `10.20.4.0/24` is free:
`ip -4 route` must not show `10.20.4.0`.

Install Ansible on your computer (the control node; the VMs need nothing, they already have Python 3).
This is the way the Ansible documentation shows for systems like Ubuntu, with `pipx`
(https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html). The version is locked:

```sh
sudo apt install -y pipx
pipx install ansible-core==2.22.0       # ansible-core: Ansible and its built-in modules, all this lab needs
pipx ensurepath                         # puts ~/.local/bin on your PATH: log out and back in, or open a new terminal
ansible --version                       # core 2.22.0
```

(`sudo apt install ansible` also works on Ubuntu 26.04, with an older version.)

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only
tofu init
tofu test                                     # plan-only checks, nothing is created
tofu plan                                     # Plan: 11 to add, 0 to change, 0 to destroy
tofu apply                                    # type yes: two VMs, with no nginx yet

tofu output -raw ansible_inventory > ansible/inventory.ini    # the list of machines, written by OpenTofu
cat ansible/inventory.ini
cd ansible                                    # run Ansible from this folder
ansible web -i inventory.ini -m ansible.builtin.ping          # two times "pong"
ansible-playbook -i inventory.ini site.yml    # first run: PLAY RECAP shows changed=3 on both VMs
curl "http://$(tofu -chdir=.. output -raw web_1_ip)"          # Hello from web-1
curl "http://$(tofu -chdir=.. output -raw web_2_ip)"          # Hello from web-2

ansible-playbook -i inventory.ini site.yml    # second run: changed=0 on both VMs

# Change one line of roles/nginx/templates/index.html.j2, then look before you leap:
ansible-playbook -i inventory.ini site.yml --check --diff     # shows the change, applies nothing
ansible-playbook -i inventory.ini site.yml    # applies it: changed=2 (the template and the handler)
cd ..

./verify.sh "$(tofu output -raw web_1_ip)" "$(tofu output -raw web_2_ip)"
```

The practice task: write a second role, `tmux`, in `ansible/roles/tmux/`. It installs the package `tmux` and puts
a config file `/etc/tmux.conf` on both VMs, with the VM's own name in it (use a template, like the nginx role).
Add it to `ansible/site.yml`. Run the playbook twice: the second run must report `changed=0`.

```sh
./check.sh                                    # the practice check: RESULT: PASS
tofu destroy                                  # type yes
rm ansible/inventory.ini                      # a generated file; never edit it by hand, make a new one instead
virsh -c qemu:///system pool-list --all       # no config-data
virsh -c qemu:///system vol-list default      # no config-* volumes
virsh -c qemu:///system list --all            # no config-web-1, config-web-2
virsh -c qemu:///system net-list --all        # no config-net
```

Run Ansible only after `cloud-init` has finished on the VM: the first task of the role waits for it
(`cloud-init status --wait`), so the playbook does not fight cloud-init for the package manager.
Make a new `inventory.ini` after every `tofu apply` that replaces a VM: the address can change.
The host-key options in the inventory are fine for a throwaway lab, never for real servers.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine config-web-1 --nvram`.
