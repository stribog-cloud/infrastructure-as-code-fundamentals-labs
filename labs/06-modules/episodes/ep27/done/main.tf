# START POINT of unit 6: unit 5's code, as it was (one for_each block of each kind, no
# module), with this unit's names and network. Apply it in your own folder to get real
# VMs; the unit then refactors this same folder into a module (see ../README.md): the
# state stays where it is, and moved blocks tell OpenTofu where each object went.
# Changes from unit 5: the prefix is mod, the network 10.20.6.0/24, and wait_for_ip
# names no network (a lease is enough).

# The web servers. Unit 4 had two copied blocks, one for web-1 and one for web-2. Now
# there is one block of each kind, and for_each makes one copy for every name in var.web
# (variables.tf). Add a name: one more VM. Remove a name: that VM goes, and the others
# are not touched. Inside a block, each.key is the name the copy is for ("web-1",
# "web-2", ...). OpenTofu calls a copy by its name: libvirt_domain.web["web-2"]. Unit
# 3's data disk is gone: every VM in the fleet is the same.

# The VM disks: a thin 10 GiB layer on top of the read-only Ubuntu image, one for each
# name.
resource "libvirt_volume" "disk" {
  for_each = var.web

  name     = "${var.name}-${each.key}-disk.qcow2"
  pool     = "default"
  capacity = 10 * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }

  backing_store = {
    path   = var.base_image
    format = { type = "qcow2" }
  }
}

# cloud-init settings, one for each name. local-hostname is the name the VM tells the
# network's DHCP server: that is what its DNS name comes from.
resource "libvirt_cloudinit_disk" "init" {
  for_each = var.web

  name = "${var.name}-${each.key}-init"

  user_data = templatefile("${path.module}/cloud-init.yaml", {
    ssh_public_key = trimspace(file("${path.module}/${var.ssh_public_key_file}"))
  })
  meta_data = yamlencode({
    instance-id    = "${var.name}-${each.key}"
    local-hostname = each.key
  })
}

resource "libvirt_volume" "init" {
  for_each = var.web

  name = "${var.name}-${each.key}-init.iso"
  pool = "default"

  # libvirt_cloudinit_disk.init[each.key]: the cloud-init disk with the same name as
  # this copy.
  create = { content = { url = libvirt_cloudinit_disk.init[each.key].path } }
}

# The virtual machines: 2 vCPU each, memory from the variable, all on our own network.
resource "libvirt_domain" "web" {
  for_each = var.web

  name        = "${var.name}-${each.key}"
  type        = "kvm"
  vcpu        = 2
  memory      = var.memory_mib
  memory_unit = "MiB"
  running     = true

  # Give the guest the host's CPU features, and boot with UEFI (q35 + ACPI).
  cpu      = { mode = "host-passthrough" }
  features = { acpi = true }

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
    firmware     = "efi"
  }

  devices = {
    disks = [
      {
        # By file path, not by pool and volume name: Ubuntu's AppArmor helper for
        # libvirt only lets QEMU open disks it can see as files.
        source = { file = { file = libvirt_volume.disk[each.key].path } }
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        source = { file = { file = libvirt_volume.init[each.key].path } }
        target = { dev = "sda", bus = "sata" }
      },
    ]

    interfaces = [
      {
        type   = "network"
        model  = { type = "virtio" }
        source = { network = { network = libvirt_network.lab.name } }

        # Wait until the network has given this VM an address from the DHCP range.
        wait_for_ip = { source = "lease" }
      },
    ]

    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]

    # A serial console: virsh -c qemu:///system console mod-web-1 shows the boot.
    consoles = [{ target = { type = "serial", port = 0 } }]
  }
}

# Ask libvirt which address each VM got. for_each over the VMs: one lookup for each of
# them. each.value is the whole VM, so each.value.name is its libvirt name (mod-web-1,
# ...).
data "libvirt_domain_interface_addresses" "web" {
  for_each = libvirt_domain.web

  domain = each.value.name
  source = "lease"
}
