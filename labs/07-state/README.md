# Unit 7 lab: state in a store, drift, and the lock

Starts from unit 6's folder. Until now OpenTofu kept its **state** (its record of which real object belongs to which
block of code) in the file `terraform.tfstate` in this folder: the **local backend**. This unit moves it to a bucket in
a small **S3-compatible store** that runs on your own machine, listening on `127.0.0.1` only. Then a VM is shut down
behind OpenTofu's back (**drift**), a plan finds it, and the apply that repairs it holds the **lock** on the state while
a second run, in a second terminal, is refused. The network moves to `10.20.7.0/24` so that it does not clash with
unit 6's. Everything it creates is named `state-*`.

What changed from unit 6: `backend.tf.example` (the S3 backend block) and `store/` (the store's scripts) are new;
`verify.sh` also checks where the state is and that there is no drift; `check.sh` is the new practice check; `start/`,
`pinned/` and `moved.tf.example` are gone (the refactor is done).

The store is Versity S3 Gateway (versitygw) 1.11.0. Everything that is special to it is in `store/` and in
`backend.tf.example`; the rest of the lab only knows "an S3-compatible store at `127.0.0.1:7070`". The store is not built
by this lab's OpenTofu code: it holds that code's state, and a store cannot keep the state of the code that creates it.

Before you start: unit 6's host setup is done (with Ansible and `jq`), 3 GiB of free memory (two 1 GiB VMs and the
store), 5 GiB free under `/var/lib/libvirt`, 1 GiB free under `/srv`, and `10.20.7.0/24` is free: `ip -4 route` must
not show `10.20.7.0`. `store/start.sh` uses `sudo`, downloads the store's package from GitHub and checks its sha256.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only

# 1. The fleet, with the state in a local file, as before.
tofu init
tofu apply                                    # type yes: Plan: 9 to add
tofu state list                               # the record: the network, and module.web["web-1"]... and ["web-2"]...
tofu output -raw ansible_inventory > ansible/inventory.ini
(cd ansible && ansible-playbook -i inventory.ini site.yml)

# 2. The store. Read store/start.sh first: it installs the store, makes throwaway keys in store/.env, starts it, makes the bucket.
store/start.sh
store/ls.sh                                   # bucket tfstate: (no objects)

# 3. Move the state into the store.
cp backend.tf.example backend.tf              # read it: where the state goes, and how to reach the store
source store/.env                             # the keys, for this terminal: nothing is printed
tofu init -migrate-state                      # "Do you want to copy existing state to the new backend?" type yes
store/ls.sh                                   # lab/terraform.tfstate is in the bucket
ls -l terraform.tfstate*                      # terraform.tfstate is now empty (0 bytes); the old state is in terraform.tfstate.backup
rm terraform.tfstate                          # the empty file: nothing in it
mv terraform.tfstate.backup terraform.tfstate.before-store   # the old local copy, out of the way (kept, not deleted)
tofu plan                                     # No changes: the state in the store is the one in use
./verify.sh                                   # RESULT: PASS

# 4. Drift: web-1 is shut down outside OpenTofu.
virsh -c qemu:///system shutdown state-web-1
virsh -c qemu:///system list --all            # state-web-1 shut off
tofu plan -refresh-only                       # changed outside OpenTofu: web-1 running true -> false (and each disk's
                                              # physical size: the VMs wrote to their disks, which is normal)
tofu plan                                     # ~ running = false -> true: Plan: 0 to add, 1 to change, 0 to destroy

# 5. The lock: two terminals in this folder, both after source store/.env.
#    Terminal 1:
tofu apply                                    # stops at "Enter a value:" and holds the lock: do not answer yet
#    Terminal 2:
tofu plan                                     # Error acquiring the state lock, with the lock's ID, who holds it, and since when
tofu plan -lock-timeout=3m                    # waits for the lock instead
#    Terminal 1: type yes. web-1 starts, the lock is released, and terminal 2's plan runs: No changes.
virsh -c qemu:///system list --all            # both VMs running
./verify.sh                                   # RESULT: PASS
```

The `virsh` word `shutdown` asks the guest to power off, as the power button does. `virsh destroy` pulls the plug, and it
does **not** delete the VM or its disks: the name misleads.

The lock is the object `lab/terraform.tfstate.tflock`, next to the state, while a run holds it. `store/cat.sh
lab/terraform.tfstate.tflock` prints it (its ID, the operation, who, when). `tofu force-unlock LOCK_ID` deletes a lock
by hand: only after a run crashed and left its lock behind, and only when you are sure nobody else is running.
Never on a lock that a running apply holds.

The practice task: move the state to a new key in the same bucket, `practice/terraform.tfstate` (change the key in
`backend.tf`, then `tofu init -migrate-state`). Then shut down web-2 behind OpenTofu's back, find the drift with a plan,
and repair it with OpenTofu.

```sh
virsh -c qemu:///system shutdown state-web-2  # after the state has moved to the new key
./check.sh                                    # the practice check: RESULT: PASS
tofu destroy                                  # type yes: web-1, web-2 and the network
rm ansible/inventory.ini                      # a generated file
store/ls.sh                                   # the state objects stay: practice/terraform.tfstate is now empty
store/stop.sh                                 # the store stops; its data and keys stay for later units
virsh -c qemu:///system list --all            # no state-* VMs
virsh -c qemu:///system vol-list default      # no state-* volumes
virsh -c qemu:///system net-list --all        # no state-net
```

Every terminal that runs `tofu` needs `source store/.env` first. Without it: `No valid credential sources found`.
`store/.env` is in `.gitignore`: never commit it, never show it. The keys are throwaway keys for this store only.
`tofu init -migrate-state` is needed again whenever the backend block changes ("Backend initialization required").
After the practice, `lab/terraform.tfstate` in the bucket is an old copy that still lists VMs that are gone: the state in
use is the one `tofu init` set up last (`.terraform/terraform.tfstate` records which).
`store/start.sh` starts the store again, with its data and keys as they were. `store/remove.sh` deletes the store, its
data folder (every state in it) and its keys for good: only when you are done with the course.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine state-web-1 --nvram`.
