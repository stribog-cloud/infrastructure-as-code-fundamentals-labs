# A storage pool of type "dir": a folder on the host that holds volumes (the disks of
# VMs). It lives under /var/lib/libvirt/images/ because Ubuntu's AppArmor profile for
# libvirt lets QEMU read disks there.
resource "libvirt_pool" "data" {
  name   = "${var.name}-data"
  type   = "dir"
  target = { path = "/var/lib/libvirt/images/${var.name}-data" }
}

# The data disk: an empty qcow2 volume in that pool, with its own lifetime. web-1 can be
# rebuilt (tofu apply -replace=...) and this volume is not touched. tofu destroy removes
# it, with the pool.
resource "libvirt_volume" "data" {
  name     = "${var.name}-web-1-data.qcow2"
  pool     = libvirt_pool.data.name
  capacity = var.data_disk_gib * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }
}
