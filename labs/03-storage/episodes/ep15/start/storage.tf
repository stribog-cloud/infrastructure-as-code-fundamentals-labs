# A storage pool of type "dir": a folder on the host that holds volumes (the disks of
# VMs). It lives under /var/lib/libvirt/images/ because Ubuntu's AppArmor profile for
# libvirt lets QEMU read disks there.
resource "libvirt_pool" "data" {
  # TYPE HERE (3): the pool: name, type dir, folder
  # names: name = "${var.name}-data"
  # names: type = "dir"
  # shape: target = { path = "/var/lib/libvirt/images/${var.name}-data" }
}

# The data disk: an empty qcow2 volume in that pool, with its own lifetime. web-1 can be
# rebuilt (tofu apply -replace=...) and this volume is not touched. tofu destroy removes
# it, with the pool.
resource "libvirt_volume" "data" {
  # TYPE HERE (4): the volume: name, pool, size, format
  # names: name = "${var.name}-web-1-data.qcow2"
  # names: pool = libvirt_pool.data.name
  # names: capacity = var.data_disk_gib * 1024 * 1024 * 1024
  # hint: the variable is in GiB, the argument is in bytes
  # shape: target = { format = { type = "qcow2" } }
}
