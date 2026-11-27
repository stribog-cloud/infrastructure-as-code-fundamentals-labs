# Worked solution: the unit 3 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: `web-2` gets its own data disk (`storage-web-2-data.qcow2`, 1 GiB, the same
pool), is rebuilt without losing the file on that disk, and the disk is grown to 2 GiB.
Stuck? `HINTS.md` has three hints, one at a time.

`main.tf` and `storage.tf` here are the whole files with the change in them. Copy them
over yours, from your lab folder (the path is the top folder of this repo):

```sh
S=~/iac-labs/solutions/03-storage
cp $S/main.tf $S/storage.tf .
tofu plan                                     # read the summary line
# a new OS disk, so that cloud-init formats and mounts the new data disk
tofu apply -replace=libvirt_volume.web_2_disk -replace=libvirt_domain.web_2
```

Then, on `web-2` (`ip=$(tofu output -raw web_2_ip); source vm.sh`):

```sh
vm "echo 'proof from before' | sudo tee /data/proof.txt; sync"
./save-before.sh                              # before.txt: the three lines check.sh reads
tofu apply -replace=libvirt_volume.web_2_disk -replace=libvirt_domain.web_2   # rebuild
virsh -c qemu:///system blockresize storage-web-2 vdb 2G
vm sudo resize2fs /dev/vdb
./check.sh                                    # RESULT: PASS
```

`wrong/` holds two answers that look right and are not (`destroy-all` and
`reboot-only`): each one is a patch of the same file changes and a `.expect` file with
the checks that must FAIL when it is done the wrong way. They are for the repo's own
tests (`tests/check-negative.sh`).
