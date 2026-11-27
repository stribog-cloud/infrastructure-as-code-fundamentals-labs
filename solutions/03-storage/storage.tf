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

  # The provider cannot change the size of a volume (apply fails with "Update Not
  # Supported") and never reads the real size back. So we grow the disk with virsh
  # blockresize and tell OpenTofu to leave the size alone. The variable data_disk_gib
  # only sets the size at creation.
  lifecycle {
    ignore_changes = [capacity]
  }
}

# web-2's data disk: the same as web-1's, but 1 GiB. Its filesystem survives a rebuild
# of web-2 for the same reason: the volume is not part of the VM.
resource "libvirt_volume" "data_2" {
  name     = "${var.name}-web-2-data.qcow2"
  pool     = libvirt_pool.data.name
  capacity = 1 * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }

  lifecycle {
    ignore_changes = [capacity]
  }
}
