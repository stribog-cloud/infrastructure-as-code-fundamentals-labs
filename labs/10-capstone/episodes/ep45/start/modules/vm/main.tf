# One VM: its disk, its cloud-init disk, and the domain. These are unit 5's blocks,
# moved here: there is no for_each any more (the root module calls this module once for
# each machine), and every value that can differ between machines comes from a variable.
# The domain is called "this": the one VM this module describes.

# Unit 8: remembers which image the disk starts from. The provider cannot change a
# disk's base in place ("Storage volumes cannot be updated"): when base_image changes,
# this is replaced, and so is the disk (replace_triggered_by below).
resource "terraform_data" "base" {
  triggers_replace = var.base_image
}

# The VM disk: a thin layer on top of the read-only base image.
resource "libvirt_volume" "disk" {
  name     = "${var.name}-disk.qcow2"
  pool     = "default"
  capacity = var.disk_gib * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }

  backing_store = {
    path   = var.base_image
    format = { type = "qcow2" }
  }

  lifecycle {
    replace_triggered_by = [terraform_data.base] # a new base image: a new disk
  }
}

# cloud-init settings. local-hostname is the name the VM tells the network's DHCP
# server: that is what its DNS name comes from.
resource "libvirt_cloudinit_disk" "init" {
  name      = "${var.name}-init"
  user_data = var.user_data
  meta_data = yamlencode({
    instance-id    = var.name
    local-hostname = var.hostname
  })

  # Unit 10: the network settings, for every card. Without this, cloud-init switches on
  # DHCP for one card only (its "fallback"), and a VM with two cards gets no address on
  # the second. Here: DHCP on every card whose name starts with en (enp1s0, enp2s0...).
  # The same file for a VM with one card changes nothing for it.
  network_config = yamlencode({
    version = 2
    ethernets = {
      all = {
        match = { name = "en*" }
        dhcp4 = true
      }
    }
  })
}

resource "libvirt_volume" "init" {
  name   = "${var.name}-init.iso"
  pool   = "default"
  create = { content = { url = libvirt_cloudinit_disk.init.path } }
}

resource "libvirt_domain" "this" {
  name        = var.name
  type        = "kvm"
  vcpu        = var.vcpu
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
        source = { file = { file = libvirt_volume.disk.path } }
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        source = { file = { file = libvirt_volume.init.path } }
        target = { dev = "sda", bus = "sata" }
      },
    ]

    # Unit 10: one network card for each entry in var.networks. A for expression makes
    # the list: the same card as before, once per network. A card without a fixed MAC
    # gets mac = null, which means "not set": libvirt picks one.
    interfaces = [
      for n in var.networks : {
        type   = "network"
        model  = { type = "virtio" }
        source = { network = { network = n.name } }
        mac    = n.mac == null ? null : { address = n.mac }

        # Wait until this card has an address from its network's DHCP server: an address
        # inside that network's range.
        wait_for_ip = { source = "lease", network = n.cidr }
      }
    ]

    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]

    # A serial console: virsh -c qemu:///system console <vm name> shows the boot.
    consoles = [{ target = { type = "serial", port = 0 } }]
  }

  # Unit 8: a new base image means a new disk, and a new disk needs a new VM: replace
  # the domain whenever its disk is replaced, instead of changing a running VM's disk
  # under it. The plan says "replaced".
  lifecycle {
    replace_triggered_by = [libvirt_volume.disk]
  }
}

# Ask libvirt which addresses the VM got: one list of addresses for each network card.
data "libvirt_domain_interface_addresses" "this" {
  domain = libvirt_domain.this.name
  source = "lease"
}
