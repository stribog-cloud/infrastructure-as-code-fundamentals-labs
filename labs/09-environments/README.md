# Unit 9 lab: environments and testing

Starts from unit 8's folder. Until now the lab had one folder, one state and one set of values. Here the same code builds
two **environments**: `dev` (one small web server) and `prod` (two bigger ones). Each has its own folder (`envs/dev`,
`envs/prod`), its own state object in the store, its own network and its own sizes. And the code is **tested**: `tofu test`
checks the settings of both environments in seconds, with nothing built, and one more test really builds a VM and cleans
up after itself. Before that, episode 34 shows the other way to keep environments apart, **CLI workspaces**, with a small throwaway demo
in `workspaces-demo/` (one empty network named `ws-<workspace>`, its own state key in the store); the course then uses a
folder per environment, for the reasons that episode gives. Every dev object is named `dev-*` and every prod object
`prod-*`. Dev's network is `10.20.9.0/24` and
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

**Episodes, skeletons and restart points.** `episodes/ep34/` to `episodes/ep37/` each hold the episode's
`start/` set (skeleton files with gaps: a gap is a line `# TYPE HERE (n): what to type` that you replace by your
own lines; the rest of the code is ready-made), `answers/` (the typed lines for every gap, in order) and `done/`
(the finished files). Start an episode with `cp -r episodes/ep35/start/. .`, type into the gaps, delete each
marker line, and compare with `diff -r episodes/ep35/done/envs envs` (only what you typed wrong shows). Stuck at
episode 34, 35, 36 or 37: copy its `start/` set again. The folder you cloned is the finished state, equal to
`episodes/ep37/done/`. `tests/skeleton.sh` proves that every skeleton plus its answers equals `done`.

Before you start: unit 7's host setup (the store's package, `jq`), 8 GiB of free memory (dev 1 GiB; prod 2 x 2 GiB; one more
GiB during the apply test; the practice adds another dev server), 10 GiB free under `/var/lib/libvirt`, `/dev/kvm`
usable by you, the Ubuntu cloud image from episode 3, and `10.20.9.0/24`, `10.20.19.0/24` and `10.20.99.0/24` free:
`ip -4 route` must not show `10.20.9.0`, `10.20.19.0` or `10.20.99.0`.

```sh
# LAB SHORTCUT: no passphrase on the key, so scripts never stop to ask; a real key has one.
ssh-keygen -t ed25519 -N '' -f lab_key        # a throwaway key for this lab only
tofu fmt -check -recursive                    # no output: every file is formatted

# 1. The store from units 7 and 8, with a state key for each environment.
store/start.sh
# the keys, for this terminal: nothing is printed
source store/.env

# 1b. Episode 34: workspaces, on a throwaway demo. Copy the start set (workspaces-demo/ with its
#     key, a network and an output left to type), type, delete the marker lines.
cp -r episodes/ep34/start/. .
tofu -chdir=workspaces-demo init
tofu -chdir=workspaces-demo workspace show    # default
tofu -chdir=workspaces-demo apply             # type yes: ws-default
tofu -chdir=workspaces-demo workspace new test
tofu -chdir=workspaces-demo workspace list    # default and * test
tofu -chdir=workspaces-demo plan              # Plan: 1 to add: the new workspace has its own empty state
tofu -chdir=workspaces-demo apply             # type yes: ws-test, next to ws-default
store/ls.sh                                   # the default key, and env:/test/ with the same key
tofu -chdir=workspaces-demo workspace select default
tofu -chdir=workspaces-demo workspace delete test   # refused: the workspace still holds a network
# clean up: destroy the test copy, select default, delete test, destroy default
tofu -chdir=workspaces-demo workspace select test
tofu -chdir=workspaces-demo destroy           # type yes
tofu -chdir=workspaces-demo workspace select default
tofu -chdir=workspaces-demo workspace delete test
tofu -chdir=workspaces-demo destroy           # type yes
virsh -c qemu:///system net-list --all        # no ws-* network

# 2. Unit tests of the module (episode 37 types the run too_many_servers and the integration
#    test's provider, command and first assertion; episode 36 types dev's test file): a mock provider, so nothing is built.
cd modules/web_stack
tofu init
tofu test -filter=tests/unit.tftest.hcl       # Success! 6 passed, 0 failed.
cd ../..

# 3. The environments: each one starts with its own state key; each one has a settings
#    test.
# Successfully configured the backend "s3"; key unit9/dev/terraform.tfstate
tofu -chdir=envs/dev init
tofu -chdir=envs/dev test                     # Success! 4 passed, 0 failed.
tofu -chdir=envs/prod init                    # key unit9/prod/terraform.tfstate
tofu -chdir=envs/prod test                    # Success! 5 passed, 0 failed.

# 4. A test that fails, on purpose (planned error of episode 37): make every VM name lose its environment prefix, read
#    the message, put it back.
sed -i 's|name     = "${var.name}-${each.key}"|name     = each.key|' \
  modules/web_stack/main.tf
# fail: every VM name must start with ...
(cd modules/web_stack && tofu test -filter=tests/unit.tftest.hcl)
sed -i 's|name     = each.key|name     = "${var.name}-${each.key}"|' \
  modules/web_stack/main.tf
# Success! 6 passed, 0 failed.
(cd modules/web_stack && tofu test -filter=tests/unit.tftest.hcl)

# 5. The apply test: it builds a network and a VM, checks the VM's address, and destroys
#    both. About a minute. If an assertion fails, the test still destroys what it built.
# Success! 1 passed, 0 failed.
(cd modules/web_stack && tofu test -filter=tests/integration.tftest.hcl)
virsh -c qemu:///system list --all            # no itest-* VM
virsh -c qemu:///system net-list --all        # no itest-net

# 6. Build both environments. Episode 35 types dev's values and its state key (the start set:
#    cp -r episodes/ep35/start/. .). Prod is applied from a saved plan: the plan is written to
#    a file, then exactly that plan is applied.
tofu -chdir=envs/dev apply                    # type yes: Plan: 6 to add
tofu -chdir=envs/prod plan -out=prod.plan     # Plan: 11 to add; saved in envs/prod/prod.plan
tofu -chdir=envs/prod apply prod.plan         # applies the saved plan: no question, no new plan
# two state objects: unit9/dev/... and unit9/prod/...
store/ls.sh
# RESULT: PASS (the VMs need about two minutes to install nginx: it waits)
./verify.sh
```

The practice task: QA needs a second web server in dev. Add `"web-2"` to `web` in `envs/dev/dev.auto.tfvars`. Run
`tofu -chdir=envs/dev test`: it fails, because the dev test says dev has exactly one web server. That is the test doing its job.
The change is deliberate, so change the test to say two (`dev_has_one_web_server` in `envs/dev/tests/dev.tftest.hcl`), run
the test again (it passes), then apply dev (the plan adds one VM and leaves the network alone). Prod must not change. Last, add
one more `run` to the dev test that asserts that dev's subnet starts with `10.20.9.`: a test that can fail, which `check.sh`
proves by changing the subnet in a throwaway copy.
A worked solution is in `solutions/09-environments/` at the top of this repo: try the task first.

```sh
./check.sh                                    # the practice check: RESULT: PASS
./check.sh --hint 1                           # stuck for 15 minutes: open hint 1
tofu -chdir=envs/prod destroy                 # type yes: prod's network and two VMs
tofu -chdir=envs/dev destroy                  # type yes: dev's network and its VMs
# the store stops; its data and keys stay for later units
store/stop.sh
virsh -c qemu:///system list --all            # no dev-*, prod-* or itest-* VMs
virsh -c qemu:///system vol-list default      # no dev-*, prod-* or itest-* volumes
virsh -c qemu:///system net-list --all        # no dev-net, prod-net or itest-net
```

**Stuck for 15 minutes on the practice?** Open hint 1 (`./check.sh --hint 1`, or
`solutions/09-environments/HINTS.md`); open hint 2 and then hint 3 only if you are still stuck.
`check.sh` prints one `hint:` line under every check that fails, saying what it tested.

**Something went wrong and you want a clean slate?** `./cleanup.sh` (it asks for `yes`; or `./cleanup.sh --yes`):
destroys both environments and the workspaces demo (every workspace, after loading `store/.env`), removes every `dev-*`,
`prod-*`, `itest-*` and `ws-*` object that is still left in libvirt, removes the demo's state objects from the store and
saved plans, and prints the leftover check (no object, no workspace key `env:/...` left). It never touches the Ubuntu base image, your
`lab_key`, or the store and its data (`store/stop.sh` and `store/remove.sh` do that).

**Serial console.** Every VM has one: `virsh -c qemu:///system console dev-web-1` shows the boot and the login prompt
(leave with `Ctrl+]`). Use it when a VM does not come up and ssh does not answer.

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `modules/web_stack/cloud-init.yaml` | a password, or `sudo` limited to named commands |
| host-key checking off, host keys not kept | `vm.sh` | keep checking on and keep `known_hosts` |
| a key without a passphrase | the `lab_key` made above | a passphrase and an agent |
| the state store on plain `http`, no encryption, no versioning | `store/lib.sh` | an encrypted, versioned bucket over `https` |
| dev and prod share one host, one store and one set of keys | `envs/*/backend.tf` | each environment has its own credentials or account, and reviewed plans |

`tests/shortcuts.sh` checks that every such line carries a `LAB SHORTCUT:` comment.
