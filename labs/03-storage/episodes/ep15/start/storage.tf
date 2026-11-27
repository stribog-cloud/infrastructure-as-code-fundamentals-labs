# A storage pool of type "dir": a folder on the host that holds volumes (the disks of
# VMs). It lives under /var/lib/libvirt/images/ because Ubuntu's AppArmor profile for
# libvirt lets QEMU read disks there.
# TYPE HERE (5): the pool: name, type dir, folder

# The data disk: an empty qcow2 volume in that pool, with its own lifetime. web-1 can be
# rebuilt (tofu apply -replace=...) and this volume is not touched. tofu destroy removes
# it, with the pool.
# TYPE HERE (6): the volume: name, pool, size, format
