# Unit 9 lab: environments and testing

Starts from unit 8's folder. Until now the lab had one folder, one state and one set of values. Here the same code builds
two **environments**: `dev` (one small web server) and `prod` (two bigger ones). Each has its own folder (`envs/dev`,
`envs/prod`), its own state object in the store, its own network and its own sizes. And the code is **tested**: `tofu test`
checks the settings of both environments in seconds, with nothing built, and one more test really builds a VM and cleans
up after itself. Every dev object is named `dev-*` and every prod object `prod-*`. Dev's network is `10.20.9.0/24` and
prod's is `10.20.19.0/24`; the apply test uses `itest-*` and `10.20.99.0/24`.

What changed from unit 8: the network and the fleet moved into one module, `modules/web_stack`, which calls unit 8's
`modules/vm` (unchanged). The module's inputs are what can differ between environments: name, subnet, the list of web
servers, memory and CPUs. `envs/dev` and `envs/prod` are small: `backend.tf` (the only difference between them is the
state key), `main.tf` (the provider and one call of the module), `variables.tf`, `outputs.tf` and a `.auto.tfvars` file
with the environment's own values. `tests/` folders hold the tests: `modules/web_stack/tests/unit.tftest.hcl` (the
module's logic, mock provider), `modules/web_stack/tests/integration.tftest.hcl` (the one real apply test), and one
settings test for each environment (`envs/dev/tests/dev.tftest.hcl`, `envs/prod/tests/prod.tftest.hcl`).
Packer, Ansible and the timing are not in this folder: the environments need none of them. The page on each web server is
written by cloud-init (the file `modules/web_stack/cloud-init.yaml`), and it says which server and which environment
answered. The VMs start from the plain Ubuntu cloud image; to use unit 8's golden image instead, change the default of
`base_image` in `envs/*/variables.tf` (nginx is installed on first boot only if the image does not have it).

Before you start: unit 7's host setup (the store's package, `jq`), 8 GiB of free memory (dev 1 GiB; prod 2 x 2 GiB; one more
GiB during the apply test; the practice adds another dev server), 10 GiB free under `/var/lib/libvirt`, `/dev/kvm`
usable by you, the Ubuntu cloud image from episode 3, and `10.20.9.0/24`, `10.20.19.0/24` and `10.20.99.0/24` free:
`ip -4 route` must not show `10.20.9.0`, `10.20.19.0` or `10.20.99.0`.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key        # a throwaway key for this lab only
tofu fmt -check -recursive                    # no output: every file is formatted

# 1. The store from units 7 and 8, with a state key for each environment.
store/start.sh
source store/.env                             # the keys, for this terminal: nothing is printed

# 2. Unit tests of the module: a mock provider, so nothing is built.
cd modules/web_stack
tofu init
tofu test -filter=tests/unit.tftest.hcl       # Success! 6 passed, 0 failed.
cd ../..

# 3. The environments: each one starts with its own state key; each one has a settings test.
tofu -chdir=envs/dev init                     # Successfully configured the backend "s3"; key unit9/dev/terraform.tfstate
tofu -chdir=envs/dev test                     # Success! 4 passed, 0 failed.
tofu -chdir=envs/prod init                    # key unit9/prod/terraform.tfstate
tofu -chdir=envs/prod test                    # Success! 5 passed, 0 failed.

# 4. A test that fails, on purpose: make every VM name lose its environment prefix, read the message, put it back.
sed -i 's|name     = "${var.name}-${each.key}"|name     = each.key|' modules/web_stack/main.tf
(cd modules/web_stack && tofu test -filter=tests/unit.tftest.hcl)    # fail: every VM name must start with ...
sed -i 's|name     = each.key|name     = "${var.name}-${each.key}"|' modules/web_stack/main.tf
(cd modules/web_stack && tofu test -filter=tests/unit.tftest.hcl)    # Success! 6 passed, 0 failed.

# 5. The apply test: it builds a network and a VM, checks the VM's address, and destroys both. About a minute.
(cd modules/web_stack && tofu test -filter=tests/integration.tftest.hcl)   # Success! 1 passed, 0 failed.
virsh -c qemu:///system list --all            # no itest-* VM
virsh -c qemu:///system net-list --all        # no itest-net

# 6. Build both environments.
tofu -chdir=envs/dev apply                    # type yes: Plan: 6 to add
tofu -chdir=envs/prod apply                   # type yes: Plan: 11 to add
store/ls.sh                                   # two state objects: unit9/dev/... and unit9/prod/...
./verify.sh                                   # RESULT: PASS (the VMs need about two minutes to install nginx: it waits)
```

The practice task: QA needs a second web server in dev. Add `"web-2"` to `web` in `envs/dev/dev.auto.tfvars`. Run
`tofu -chdir=envs/dev test`: it fails, because the dev test says dev has exactly one web server. That is the test doing its job.
The change is deliberate, so change the test to say two (`dev_has_one_web_server` in `envs/dev/tests/dev.tftest.hcl`), run
the test again (it passes), then apply dev (the plan adds one VM and leaves the network alone). Prod must not change.

```sh
./check.sh                                    # the practice check: RESULT: PASS
tofu -chdir=envs/prod destroy                 # type yes: prod's network and two VMs
tofu -chdir=envs/dev destroy                  # type yes: dev's network and its VMs
store/stop.sh                                 # the store stops; its data and keys stay for later units
virsh -c qemu:///system list --all            # no dev-*, prod-* or itest-* VMs
virsh -c qemu:///system vol-list default      # no dev-*, prod-* or itest-* volumes
virsh -c qemu:///system net-list --all        # no dev-net, prod-net or itest-net
```
