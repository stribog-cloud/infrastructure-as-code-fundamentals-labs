# Unit 9 lab: environments and testing

Carries on from unit 8: the same module and store. Until now the lab had one folder, one state and one set of values. Here the same code builds
two **environments**: `dev` (one small web server) and `prod` (two bigger ones). Each has its own folder (`envs/dev`,
`envs/prod`), its own state object in the store, its own network and its own sizes. And the code is **tested**: `tofu test`
checks the settings of both environments in seconds, with nothing built, and one more test really builds a VM and cleans
up after itself. Before that, episode 39 shows the other way to keep environments apart, **CLI workspaces**, with a small throwaway demo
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

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code episode has a start set: the files
with gaps (`TYPE HERE` lines) that you fill, and the ready-made files that episode needs. It also holds the finished
files (`episodes/epNN/done`) and the typed lines (`episodes/epNN/answers`).

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/09-environments
mkdir -p ~/environments && cd ~/environments
# your key pair from episode 03, carried from unit 8: one key pair for the course
cp ~/golden/lab_key ~/golden/lab_key.pub .
cp -r $LAB/episodes/ep39/start/. .            # episode 39: the workspaces demo
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`): it holds every file the earlier
episodes built, so you continue from a known state. Your `lab_key` and the state are not in a start set.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands. A file you `source` (the store's keys) holds for that one terminal only: type `source store/.env` again in every terminal that runs `tofu` against the store, as each episode's commands show.

| Episode | Start set | You type |
|---|---|---|
| 39 | `ep39` | `workspaces-demo/`: the state key, a network named with `terraform.workspace`, an output |
| 40 | `ep40` | dev's five values in `envs/dev/dev.auto.tfvars` and its state key in `envs/dev/backend.tf` |
| 41 | `ep41` | `envs/dev/tests/dev.tftest.hcl`: the mock provider, the variables block, the first run |
| 42 | `ep42` | the run `too_many_servers` (unit tests of the module, a failing assertion) |
| 43 | `ep43` | the apply test: the `provider` block, `command = apply` and the first assertion |
| 44 | `ep44` | the practice task; `check.sh` comes ready-made |

`tests/skeleton.sh` (in the lab folder, not in a start set) proves that every start set plus its answers equals `done`.

Before you start: from units 1 to 8 you have OpenTofu and libvirt, your user in the `libvirt` and `kvm` groups, the
Ubuntu cloud image from episode 3, `jq` (unit 5), the store's package and its data (unit 7), and your folder `~/golden`
with your key pair from episode 03 and the store's keys in `~/golden/store/.env`. Nothing of unit 8 is running: unit 8
ended with `tofu destroy` and `store/stop.sh` (`virsh -c qemu:///system list --all` shows no `golden-*` VM).
8 GiB of free memory for the VMs (dev 1 GiB; prod 2 x 2 GiB; one more
GiB during the apply test; the practice adds another dev server; `setup/host-check.sh` asks for
10 GiB in all, so that your browser and editor fit too), 10 GiB free under `/var/lib/libvirt`, `/dev/kvm`
usable by you, the Ubuntu cloud image from episode 3, and `10.20.9.0/24`, `10.20.19.0/24` and `10.20.99.0/24` free:
`ip -4 route` must not show `10.20.9.0`, `10.20.19.0` or `10.20.99.0`.

What carries over from unit 8: your key pair (copied above), the store with its keys (episode 39 copies
`~/golden/store/.env`: one store, one set of keys), and unit 8's `modules/vm`, unchanged in the start sets. Lost
`~/golden`? `bash ~/iac-labs/solutions/08-golden-images/catch-up.sh` makes it again, with the store's keys.

```sh
# Episode 39: the store from units 7 and 8, then workspaces on a throwaway demo. The start set holds
# workspaces-demo/ with its key, a network and an output left to type: type, delete the marker lines.
cp ~/golden/store/.env store/                 # the store's keys from unit 8: the same store
store/start.sh
source store/.env                             # the keys, for this terminal: nothing is printed
tofu fmt -check -recursive                    # on your own: no output: every file is formatted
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
# clean up in one command: it destroys the network of every workspace, deletes the test
# workspace and removes the demo's state objects (list first, then type yes)
workspaces-demo/cleanup.sh
virsh -c qemu:///system net-list --all        # on your own: no ws-* network

# Episode 40: both environments. Copy the next start set (it holds episode 39's files too); it has dev's
# values and state key left to type. Prod is applied from a saved plan: the plan is written to a file,
# then exactly that plan is applied.
cp -r $LAB/episodes/ep40/start/. .
# a new terminal for this episode: the keys again, nothing is printed
source store/.env
# Successfully configured the backend "s3"; key unit9/dev/terraform.tfstate
tofu -chdir=envs/dev init
tofu -chdir=envs/prod init                    # key unit9/prod/terraform.tfstate
tofu -chdir=envs/dev apply                    # type yes: Plan: 6 to add
# a saved plan holds the same values as the state, in plain text: *.plan is in .gitignore
tofu -chdir=envs/prod plan -out=prod.plan     # Plan: 11 to add; saved in envs/prod/prod.plan
tofu -chdir=envs/prod apply prod.plan         # applies the saved plan: no question, no new plan
# two state objects: unit9/dev/... and unit9/prod/...
store/ls.sh
# RESULT: PASS (the VMs need about two minutes to install nginx: it waits)
./verify.sh

# Episode 41: the settings tests of the environments (mock provider, nothing is built).
cp -r $LAB/episodes/ep41/start/. .
tofu -chdir=envs/dev test                     # Success! 4 passed, 0 failed.
tofu -chdir=envs/prod test                    # Success! 5 passed, 0 failed.

# Episode 42: the unit tests of the module and a test that fails on purpose.
cp -r $LAB/episodes/ep42/start/. .
cd modules/web_stack
tofu init
tofu test -filter=tests/unit.tftest.hcl       # Success! 6 passed, 0 failed.
# planned error: make every VM name lose its environment prefix, read the message, put it back
sed -i 's|name     = "${var.name}-${each.key}"|name     = each.key|' main.tf
# Failure! 5 passed, 1 failed. every VM name must start with ...
tofu test -filter=tests/unit.tftest.hcl
sed -i 's|name     = each.key|name     = "${var.name}-${each.key}"|' main.tf
tofu test -filter=tests/unit.tftest.hcl       # Success! 6 passed, 0 failed.
# Episode 43: the apply test. Copy its start set (the unit tests are finished in it; the
# integration test has its provider block, command and first assertion left for you).
cd ~/environments
cp -r $LAB/episodes/ep43/start/. .
cd modules/web_stack
# The apply test builds a network and a VM, checks the VM's address, and destroys
# both. About a minute, with dev and prod running. If an assertion fails, it still
# destroys what it built.
tofu test -filter=tests/integration.tftest.hcl   # Success! 1 passed, 0 failed.
cd ../..
virsh -c qemu:///system list --all            # no itest-* VM
virsh -c qemu:///system net-list --all        # no itest-net
```

## Checks that need no libvirt (episode 44's recap)

`tofu validate` and `tofu test` with a mock provider build nothing, so they can run where there is no
libvirt and no store, for example in a CI job. `tofu init` would ask for the store (the backend), so the job
runs `init -backend=false`. Try it in a throwaway copy of this folder, away from the store:

```sh
rm -rf /tmp/ci && mkdir /tmp/ci && cp -r envs modules /tmp/ci && cd /tmp/ci/envs/dev
# OpenTofu has been successfully initialized! (no backend: nothing reads the store)
tofu init -backend=false
tofu validate                                 # Success! The configuration is valid.
tofu test                                     # Success! 4 passed, 0 failed.
cd - && rm -rf /tmp/ci
```

The apply test (`modules/web_stack/tests/integration.tftest.hcl`) builds real VMs, so it needs libvirt: a CI job
that has none leaves it out with `-filter=tests/unit.tftest.hcl`.

## Episode 44: the practice

A new terminal has no keys: type `source store/.env` first (nothing is printed), then copy the start set, before you change anything (it brings `check.sh`):

```sh
source store/.env
cp -r $LAB/episodes/ep44/start/. .
```

QA needs a second web server in dev. Add `"web-2"` to `web` in `envs/dev/dev.auto.tfvars`. Run
`tofu -chdir=envs/dev test`: it fails, because the dev test says dev has exactly one web server. That is the test doing its job.
The change is deliberate, so change the test to say two (`dev_has_one_web_server` in `envs/dev/tests/dev.tftest.hcl`), run
the test again (it passes), then apply dev (the plan adds one VM and leaves the network alone). Prod must not change. Last, add
one more `run` to the dev test that asserts that dev has at most three web servers (the other runs ask for exact values and
would not notice a fourth): a test that can fail, which `check.sh` proves by giving dev four web servers in a throwaway copy.
A worked solution is in `solutions/09-environments/` at the top of your clone: try the task first. Its files copy over
yours from `$LAB/../../solutions/09-environments/` (see the README there).

```sh
./check.sh                                    # the practice check: RESULT: PASS
./check.sh --hint 1                           # stuck for 15 minutes: open hint 1
# the unit ends: the code stays, the machines go; unit 10 builds its own from code
tofu -chdir=envs/prod destroy                 # type yes: prod's network and two VMs
tofu -chdir=envs/dev destroy                  # type yes: dev's network and its VMs
# the store stops; its data and keys stay: unit 10 uses them
store/stop.sh
virsh -c qemu:///system list --all            # no dev-*, prod-*, itest-* or ws-* VMs
virsh -c qemu:///system vol-list default      # no dev-*, prod-*, itest-* or ws-* volumes
virsh -c qemu:///system net-list --all        # no dev-net, prod-net, itest-net or ws-* network
```

**Stuck for 15 minutes on the practice?** Open hint 1 (`./check.sh --hint 1`); open hint 2 and then hint 3 only if you are still stuck.
`check.sh` prints one `hint:` line under every check that fails, saying what it tested.

**Something went wrong and you want a clean slate?** `./cleanup.sh` (it asks for `yes`; or `./cleanup.sh --yes`):
destroys both environments and the workspaces demo (every workspace, after loading `store/.env`), removes the
objects of this unit that are still left in libvirt, by exact name (`dev-web-1` to `dev-web-4`, the same for
`prod-` and `itest-`, their disks and networks `dev-net`, `prod-net`, `itest-net`, and `ws-default` and
`ws-test`; it prints the list first and asks), removes the demo's state objects from the store and
saved plans, and prints the leftover check (no object, no workspace key `env:/...` left). It never touches the Ubuntu base image, your
`lab_key`, or the store and its data (`store/stop.sh` and `store/remove.sh` do that).
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

**Serial console.** Every VM has one: `virsh -c qemu:///system console dev-web-1` shows the boot and the login prompt
(leave with `Ctrl+]`). Use it when a VM does not come up and ssh does not answer.

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation: tofu test](https://opentofu.org/docs/cli/commands/test/), [workspaces](https://opentofu.org/docs/language/state/workspaces/).

| Episode | Seen, not taught |
|---|---|
| 39 | `.terraform/environment`; `workspace_key_prefix`; the demo's `variables.tf` |
| 40 | `modules/web_stack` (named); `verify.sh`; the two input rules of the module; `*.plan` in `.gitignore` |
| 41 | the `variables` block of a test; `fake_key.pub`; `prod.tftest.hcl`; `unit.tftest.hcl` |
| 42 | `sed` as a way to edit a file |
| 43 | `integration.tftest.hcl` (read as a whole); `itest-` names |

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `modules/web_stack/cloud-init.yaml` | a password, or `sudo` limited to named commands |
| host-key checking off, host keys not kept | `vm.sh` | keep checking on and keep `known_hosts` |
| a key without a passphrase | your key pair from episode 03 | a passphrase and an agent |
| the state store on plain `http`, the state not encrypted (unit 7's `encryption.tf` is not carried over), no versioning | `store/lib.sh` | an encrypted, versioned bucket over `https` |
| dev and prod share one host, one store and one set of keys | `envs/*/backend.tf` | each environment has its own credentials or account, and reviewed plans |

`tests/shortcuts.sh` checks that every such line carries a `LAB SHORTCUT:` comment.
