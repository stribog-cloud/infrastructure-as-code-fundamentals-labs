# Unit 3 lab: a data disk that outlives its VM

Starts from unit 2's folder. Adds a second disk to `web-1`: a data disk of its own (2 GiB), in a storage pool of its
own, formatted and mounted at `/data` by cloud-init. Rebuild `web-1` and the data on the disk is still there.
The network moves to `10.20.3.0/24` so that it does not clash with unit 2's. Everything it creates is named `storage-*`.

What changed from unit 2: new `storage.tf` (pool of type `dir`, the data volume); `web-1` has a second `disks` entry
(`vdb`); `cloud-init.yaml` gains `fs_setup` and `mounts`, for `web-1` only; variable `data_disk_gib`; `verify.sh`
checks the disk; `check.sh` is the practice check.

Before you start: unit 1's host setup is done, 5 GiB are free under `/var/lib/libvirt`, and `10.20.3.0/24` is free:
`ip -4 route` must not show `10.20.3.0`.

```sh
ssh-keygen -t ed25519 -N '' -f lab_key       # a throwaway key for this lab only
tofu init
tofu test                                     # plan-only checks, nothing is created
tofu plan                                     # Plan: 11 to add, 0 to change, 0 to destroy
tofu apply                                    # type yes
./verify.sh "$(tofu output -raw web_1_ip)" "$(tofu output -raw web_2_ip)"
virsh -c qemu:///system pool-list --all       # storage-data is active
virsh -c qemu:///system vol-list storage-data

ip=$(tofu output -raw web_1_ip); source vm.sh
vm lsblk                                      # vdb is mounted at /data
vm "echo 'written before the rebuild' | sudo tee /data/proof.txt; sync"   # sync: write it to the disk now

# Rebuild web-1 and its OS disk. The plan must not mention the data volume.
tofu apply -replace=libvirt_volume.web_1_disk -replace=libvirt_domain.web_1    # type yes
ip=$(tofu output -raw web_1_ip)
vm cat /data/proof.txt                        # still: written before the rebuild

# Grow the data disk while web-1 runs: first the disk, then the filesystem on it.
virsh -c qemu:///system blockresize storage-web-1 vdb 4G
vm sudo resize2fs /dev/vdb
vm df -h /data                                # about 3.9G
tofu plan -var data_disk_gib=4                # No changes: storage.tf ignores the size after creation

./check.sh                                    # the practice check: RESULT: PASS
tofu destroy                                  # type yes: the data disk goes too
virsh -c qemu:///system pool-list --all       # no storage-data
virsh -c qemu:///system vol-list default      # no storage-* volumes
virsh -c qemu:///system list --all            # no storage-web-1, storage-web-2
```

Why `sync`: a rebuild switches the old VM off like pulling the plug. A file still waiting in the VM's memory is lost,
a file on the disk is not.
"Survives" means survives the VM, not `tofu destroy`: destroy removes the data disk, its pool and the pool's folder.
`virsh vol-resize` is not for a disk that a running VM uses; `virsh blockresize` is.
If a VM fails to start, an unfinished copy of it can stay defined: `virsh -c qemu:///system undefine storage-web-1 --nvram`.
