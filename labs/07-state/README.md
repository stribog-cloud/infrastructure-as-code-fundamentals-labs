# Unit 7 lab: state in a store, drift, and the lock

Carries on from unit 6: the same module and fleet. Until now OpenTofu kept its **state** (its record of which real object belongs to which
block of code) in the file `terraform.tfstate` in this folder: the **local backend**. This unit moves it to a bucket in
a small **S3-compatible store** that runs on your own machine, listening on `127.0.0.1` only. Then a VM is shut down
behind OpenTofu's back (**drift**), a plan finds it, and the apply that repairs it holds the **lock** on the state while
a second run, in a second terminal, is refused. The network moves to `10.20.7.0/24` so that it does not clash with
unit 6's. Everything it creates is named `state-*`.

Something went wrong? [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md) at the top of the repo has the fixes;
section 8 lists the errors the course shows on purpose, section 9 the ones a typing slip
or a slow start causes. A gap holds a `TYPE HERE` line and, under it, hint lines
(`names:`, `values:`, `shape:`, `text:`, `hint:`) with the exact names and values you cannot work out alone: type the lines in their place
and delete the marker and the hints. Fill every gap of a file before you run `tofu init`,
`validate` or `plan`: a block left empty is refused (TROUBLESHOOTING section 9). To find a slip,
compare with the finished file: `diff $LAB/episodes/epNN/done/FILE FILE`.

## Follow the episodes in your own folder

Work in an empty folder, not in this one (the finished files are here). Each code episode has a
start set: the files with gaps (`TYPE HERE` lines) that you fill, and every ready-made file the
episode needs (the store's scripts, the encryption settings). It also holds the finished files
(`episodes/epNN/done`) and the typed lines (`episodes/epNN/answers`). A gap is a line
`# TYPE HERE (n): what to type`: you type the lines under it and delete the marker line;
compare with `diff` against the finished file.

```sh
# the lab in your clone of this repo
LAB=~/iac-labs/labs/07-state
mkdir -p ~/state && cd ~/state
# your key pair from episode 03, carried from unit 6: one key pair for the course
cp ~/mod/lab_key ~/mod/lab_key.pub .
cp -r $LAB/episodes/ep31/start/. .            # episode 31: the backend block
```

Stuck at episode NN? Copy its start set again (`cp -r $LAB/episodes/epNN/start/. .`): it holds
every file the earlier episodes built. The commands below run in your own folder.

Every episode may be a new terminal: it starts in your home folder with no variables, so type the `LAB=` line and the `cd` into your folder again before the episode's commands. A file you `source` (the store's keys) holds for that one terminal only: type `source store/.env` again in every terminal that runs `tofu` against the store, as each episode's commands show.

| Episode | Start set | You type |
|---|---|---|
| 31 | `ep31` | the backend block in `backend.tf` |
| 32 | `ep32` | nothing: lock and drift on the backend of episode 31 |
| 33 | `ep33` | one edit: finish `encryption.tf` (delete the `fallback` block and the `method "unencrypted"` line, add `enforced = true` in `state`; compare with `episodes/ep33/after/encryption.tf`); `demo_token`, `.gitignore`, `tests/gitignore.sh` and `encryption.tf.migrating` come ready-made |
| 34 | `ep34` | the practice task; `check.sh` comes ready-made |

The finished state is the same as `episodes/ep34/done/`, except that the two settings files are
called `backend.tf.example` and `encryption.tf.example` in this folder: the lab starts with the
state in a local file. `tests/skeleton.sh` proves that every start set plus its answers equals
`done`.

What changed from unit 6: `backend.tf.example` (the S3 backend block) and `store/` (the store's scripts) are new;
`verify.sh` also checks where the state is and that there is no drift; `check.sh` is the new practice check; `start/`,
`pinned/` and `moved.tf.example` are gone (the refactor is done).

The store is Versity S3 Gateway (versitygw) 1.11.0. Everything that is special to it is in `store/` and in
`backend.tf.example`; the rest of the lab only knows "an S3-compatible store at `127.0.0.1:7070`". The store is not built
by this lab's OpenTofu code: it holds that code's state, and a store cannot keep the state of the code that creates it.

Before you start: from units 1 to 6 you have OpenTofu and libvirt, your user in the `libvirt` and `kvm` groups, the
Ubuntu cloud image from episode 3, Ansible (unit 4), `jq` (unit 5), and your folder `~/mod` with your key pair from
episode 03. Nothing of unit 6 is running: unit 6 ended with `tofu destroy` (`virsh -c qemu:///system list --all` shows
no `mod-*` VM). 3 GiB of free memory (two 1 GiB VMs and the
store), 5 GiB free under `/var/lib/libvirt`, 1 GiB free under `/srv`, and `10.20.7.0/24` is free: `ip -4 route` must
not show `10.20.7.0`. `store/start.sh` uses `sudo`, downloads the store's package from GitHub and checks its sha256.

What carries over from unit 6: your key pair, copied from `~/mod` above, and the module code, which the start set of
episode 31 holds with this unit's names (`state-*`, `10.20.7.0/24`). Lost `~/mod`?
`bash ~/iac-labs/solutions/06-modules/catch-up.sh` makes it again. The store is new here, and it is the one store of the
course: units 8, 9 and 10 use it again, with the same keys (they copy `store/.env` from your unit folder).

```sh
# 1. Episode 31 starts here: the start set (copied above) built, with the state in a local
#    file, as before.
tofu init
tofu apply                                    # type yes: Plan: 9 to add
# the record: the network, and module.web["web-1"]... and ["web-2"]...
tofu state list
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)

# 2. The store. Read store/start.sh first: it installs the store, makes throwaway keys
#    in store/.env, starts it, makes the bucket.
store/start.sh
store/ls.sh                                   # bucket tfstate: (no objects)

# 3. Then, still in episode 31: move the state into the store. Copy its start set again
#    (backend.tf with the block left for you, and the store's scripts), type the block
#    into the gap, delete the marker.
cp -r $LAB/episodes/ep31/start/. .
# compare: only what you typed differently shows
diff $LAB/episodes/ep31/done/backend.tf backend.tf
# the keys, for this terminal: nothing is printed
source store/.env
# "Do you want to copy existing state to the new backend?" type yes
tofu init -migrate-state
store/ls.sh                                   # lab/terraform.tfstate is in the bucket
# terraform.tfstate is now empty (0 bytes); the old state is in terraform.tfstate.backup:
# a copy of the state, with its secrets, stays in this folder (the .gitignore covers it)
ls -l terraform.tfstate*
# No changes: the state in the store is the one in use
tofu plan
./verify.sh                                   # RESULT: PASS

# 4. Episode 32: the planned error, then drift. The credentials first: in a second terminal
#    where store/.env was NOT sourced:
# Error: No valid credential sources found. The fix: source store/.env
tofu plan
# the fix: the keys, for this terminal: nothing is printed
source store/.env

# Drift: web-1 is shut down outside OpenTofu.
virsh -c qemu:///system shutdown state-web-1
virsh -c qemu:///system list --all            # state-web-1 shut off
# changed outside OpenTofu: web-1 running true -> false (and each disk's
# physical size: the VMs wrote to their disks, which is normal)
tofu plan -refresh-only
# ~ running = false -> true: Plan: 0 to add, 1 to change, 0 to destroy
tofu plan

# 5. Episode 32: the lock: two terminals in this folder, both after source store/.env.
#    Terminal 1:
# stops at "Enter a value:" and holds the lock: do not answer yet
tofu apply
#    Terminal 2:
# Error acquiring the state lock, with the lock's ID, who holds it, and since when
tofu plan
tofu plan -lock-timeout=3m                    # waits for the lock instead
#    Terminal 1: type yes. web-1 starts, the lock is released, and terminal 2's plan
#    runs: No changes.
virsh -c qemu:///system list --all            # both VMs running
./verify.sh                                   # RESULT: PASS

# 6. Episode 33: a secret in the state, then encryption. Copy the start set (variables,
#    outputs, .gitignore, tests/gitignore.sh and encryption.tf.migrating, ready-made).
# a new terminal for this episode: the keys first, nothing is printed
source store/.env
cp -r $LAB/episodes/ep33/start/. .
tofu apply                                    # type yes: the output demo_token is new
tofu output                                   # demo_token = <sensitive>
tofu output -raw demo_token                   # prints the value: sensitive hides, it does not encrypt
tofu state pull | jq .outputs.demo_token       # the state holds it in plain text
tests/gitignore.sh                            # on your own: the state and the keys are never committed
# Second part: encrypt the state at rest. store/cat.sh shows the state in the store as
# plain JSON, demo_token included. encryption.tf.migrating, ready-made, is the migration
# form (a fallback reads the old plain state once): read it, do not type it.
store/cat.sh lab/terraform.tfstate
# First a copy of the plain state: OpenTofu's documentation says to keep one before you
# turn encryption on. It holds the secrets in plain text: .gitignore covers the name.
store/cat.sh lab/terraform.tfstate > terraform.tfstate.before-encryption
cp encryption.tf.migrating encryption.tf
tofu apply -refresh-only                      # type yes: the state is written encrypted
store/cat.sh lab/terraform.tfstate            # ciphertext: encrypted_data, no demo_token
# Encryption covers the state only. A plan saved with "tofu plan -out" is a separate file
# and stays plain text unless you add a plan block to the encryption setup (see the
# OpenTofu documentation); keep saved plans out of git, as .gitignore does (*.plan).
# Now the fallback has done its job. Your one edit: in encryption.tf delete the fallback
# block and the method "unencrypted" line, add enforced = true inside state { }. Only
# after the -refresh-only apply above, never before: the plain state must be read once.
diff $LAB/episodes/ep33/after/encryption.tf encryption.tf   # on your own: no output: the edit is right
tofu plan                                     # No changes: tofu decrypts for you
# Planned error: a wrong passphrase cannot decrypt the state. The fix: source store/.env
TF_VAR_state_passphrase=wrong-passphrase-0123456789 tofu plan
```

The `virsh` word `shutdown` asks the guest to power off, as the power button does. `virsh destroy` pulls the plug, and it
does **not** delete the VM or its disks: the name misleads.

The lock is the object `lab/terraform.tfstate.tflock`, next to the state, while a run holds it. `store/cat.sh
lab/terraform.tfstate.tflock` prints it (its ID, the operation, who, when). `tofu force-unlock LOCK_ID` deletes a lock
by hand: only after a run crashed and left its lock behind, and only when you are sure nobody else is running.
Never on a lock that a running apply holds.

## Episode 34: the practice

A new terminal has no keys and no passphrase: type `source store/.env` first (nothing is printed; the file holds the state's passphrase too), then copy the
start set, before you change anything (it brings `check.sh`):

```sh
source store/.env
cp -r $LAB/episodes/ep34/start/. .
```

The practice task: move the state to a new key in the same bucket, `practice/terraform.tfstate` (change the key in
`backend.tf`, then `tofu init -migrate-state`). Then shut down web-2 behind OpenTofu's back, find the drift with a plan,
and repair it with OpenTofu, with the lock in the picture: in terminal 1 `tofu apply` waits at its prompt (it holds the
lock); in terminal 2 (it needs `source store/.env` too) `tofu plan 2>&1 | tee lock.txt` is refused, and `lock.txt` keeps the refusal, which names the lock on
the new key; then answer `yes` in terminal 1.
A worked solution is in `$LAB/../../solutions/07-state/` at the top of this repo: try the task first.

```sh
virsh -c qemu:///system shutdown state-web-2  # after the state has moved to the new key
./check.sh                                    # the practice check: RESULT: PASS
./check.sh --hint 1                           # stuck for 15 minutes: open hint 1
# the unit ends: the code stays, the machines go; unit 8 builds its own from code
tofu destroy                                  # type yes: web-1, web-2 and the network
rm ansible/inventory.ini                      # a generated file
# the state objects stay: practice/terraform.tfstate is now empty
store/ls.sh
# the store stops; its data and its keys (store/.env here) stay: units 8 to 10 use them
store/stop.sh
virsh -c qemu:///system list --all            # no state-* VMs
virsh -c qemu:///system vol-list default      # no state-* volumes
virsh -c qemu:///system net-list --all        # no state-net
```

**Stuck for 15 minutes on the practice?** Open hint 1 (`./check.sh --hint 1`, or
`$LAB/../../solutions/07-state/HINTS.md`); open hint 2 and then hint 3 only if you are still stuck.
`check.sh` prints one `hint:` line under every check that fails, saying what it tested.

**Something went wrong and you want a clean slate?** `./cleanup.sh` (it asks for `yes`; or
`./cleanup.sh --yes`): destroys what OpenTofu knows (after loading `store/.env`), removes the objects of this unit that
are still left in libvirt, by exact name (`state-web-1` to `state-web-4`, their disks and
`state-net`; it prints the list first and asks), removes `lock.txt` and `ansible/inventory.ini`,
and prints the leftover check. It never touches the Ubuntu base image, your `lab_key`, or the
store and its data (`store/stop.sh` and `store/remove.sh` do that).
`--yes` skips the question only if OpenTofu's state knows every VM, disk, network
and pool in the list. If one is not in the state (made by hand, by a stopped run, or
yours with the same name), it stops and deletes nothing: run `./cleanup.sh`, read the
list and type `yes`.

**Serial console.** Every VM has one: `virsh -c qemu:///system console state-web-1` shows the
boot and the login prompt (leave with `Ctrl+]`). Use it when a VM does not come up and ssh
does not answer.

### What the lab does, and what a real team does

| In this lab | A real team |
|---|---|
| the store listens on plain `http` on `127.0.0.1`, with throwaway keys | the bucket is encrypted, reached over `https`, with keys that are rotated |
| the bucket has no versioning | the bucket keeps old versions of the state, so a bad write can be rolled back |
| `backend.tf` has no `encrypt` setting | `encrypt = true` on the S3 backend |
| the state is encrypted by OpenTofu itself (`encryption.tf`), with a passphrase from `store/.env` | the same, with the key in a secrets manager or a KMS (OpenTofu has key providers for them), and a bucket that encrypts too |
| `demo_token` is a made-up value with a default | a real secret never has a default and never goes into git |

The state holds every value of every resource, secrets included, in plain text: `sensitive = true`
only hides a value in plans and in `tofu output`. Episode 33 then encrypts the state at rest with
OpenTofu's own encryption (`encryption.tf`): the store only ever holds ciphertext, while `tofu`
decrypts it for you. The passphrase is `TF_VAR_state_passphrase` in `store/.env`, with a backup in `store/passphrase.backup` (both git-ignored,
readable by you only): lose it and the state cannot be read, so a real team keeps it in a secrets manager. That is why `.gitignore` lists `*.tfstate`,
`store/.env` and the other generated files, and `tests/gitignore.sh` asks git about each one.

## Seen, not taught

Each episode shows some lines and files without teaching them: they are ready-made, the
episode names what they are for, and you copy them with the episode's single `cp`. Nothing
below is asked in a quiz. Where to read more: [OpenTofu documentation: state](https://opentofu.org/docs/language/state/), [state encryption](https://opentofu.org/docs/language/state/encryption/).

| Episode | Seen, not taught |
|---|---|
| 31 | `store/*.sh`; the four `skip_*` lines (one idea); `jq` |
| 32 | `virsh shutdown` against `virsh destroy`; `store/ls.sh` and `store/cat.sh`; the changed `outputs.tf` |
| 33 | `pbkdf2` and `aes_gcm` (names inside the block); `tofu state pull`; encrypting plan files (one sentence) |

### Lab shortcuts

Things this lab does to stay short and repeatable, which you should not copy to real servers:

| Shortcut | Where | The real way |
|---|---|---|
| passwordless `sudo` for the `learner` user | `cloud-init.yaml` | a password, or `sudo` limited to named commands |
| host-key checking off, host keys not kept | `vm.sh`, `inventory.tftpl` | keep checking on and keep `known_hosts` |
| a key without a passphrase | your key pair from episode 03 | a passphrase and an agent |
| the state store on plain `http`, no encryption, no versioning | `store/lib.sh`, `backend.tf.example` | an encrypted, versioned bucket over `https` |
| the state's passphrase kept in `store/.env`, next to the store's keys | `store/start.sh`, `encryption.tf.example` | a secrets manager or a KMS |

`tests/shortcuts.sh` checks that every such line carries a `LAB SHORTCUT:` comment.

Every terminal that runs `tofu` needs `source store/.env` first. Without it: `No valid credential sources found`.
`store/.env` is in `.gitignore`: never commit it, never show it. The keys are throwaway keys for this store only.
`tofu init -migrate-state` is needed again whenever the backend block changes ("Backend initialization required").
After the practice, `lab/terraform.tfstate` in the bucket is an old copy that still lists VMs that are gone: the state in
use is the one `tofu init` set up last (`.terraform/terraform.tfstate` records which).
`store/start.sh` starts the store again, with its data and keys as they were. `store/remove.sh` deletes the store, its
data folder (every state in it) and its keys for good: only when you are done with the course.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine state-web-1 --nvram`.
