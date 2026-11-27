# Two VMs on the private network. The blocks for web-1 and web-2 are copies of each
# other on purpose: a later unit replaces the copies with one definition. New in unit 3:
# web-1 has a second disk, the data disk (storage.tf), and its cloud-init formats and
# mounts it.

# ---------------------------------------------------------------- web-1: gets its
# address from the DHCP range

# The VM disk: a thin 10 GiB layer on top of the read-only Ubuntu image.
resource "libvirt_volume" "web_1_disk" {
  name     = "${var.name}-web-1-disk.qcow2"
  pool     = "default"
  capacity = 10 * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }

  backing_store = {
    path   = var.base_image
    format = { type = "qcow2" }
  }
}

# cloud-init settings, packed into a small ISO that the VM reads on first boot.
# local-hostname is the name the VM tells the network's DHCP server: that is what the
# DNS name comes from.
resource "libvirt_cloudinit_disk" "web_1" {
  name = "${var.name}-web-1-init"

  user_data = templatefile("${path.module}/cloud-init.yaml", {
    ssh_public_key = trimspace(file("${path.module}/${var.ssh_public_key_file}"))
    hostname       = "web-1"
    data_disk      = true # web-1 formats and mounts the data disk; web-2 has none
  })
  meta_data = yamlencode({
    instance-id    = "${var.name}-web-1"
    local-hostname = "web-1"
  })
}

resource "libvirt_volume" "web_1_init" {
  name = "${var.name}-web-1-init.iso"
  pool = "default"

  create = { content = { url = libvirt_cloudinit_disk.web_1.path } }
}

# The virtual machine: 2 vCPU, memory from the variable, on our own network.
resource "libvirt_domain" "web_1" {
  name        = "${var.name}-web-1"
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
        source = { file = { file = libvirt_volume.web_1_disk.path } }
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      # The data disk: a second disk with its own lifetime, apart from the OS disk.
      # The VM sees it as vdb.
      {
        source = { file = { file = libvirt_volume.data.path } }
        target = { dev = "vdb", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        source = { file = { file = libvirt_volume.web_1_init.path } }
        target = { dev = "sda", bus = "sata" }
      },
    ]

    interfaces = [
      {
        type   = "network"
        model  = { type = "virtio" }
        source = { network = { network = libvirt_network.lab.name } }

        # Wait until the network has given this VM an address (as in unit 1, with the
        # network's range added).
        wait_for_ip = { source = "lease", network = "10.20.3.0/24" }
      },
    ]

    # A serial console: `virsh console` shows the boot messages and the login prompt.
    consoles = [{ target = { type = "serial", port = 0 } }]

    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
  }
}

# Ask libvirt which address web-1 got.
data "libvirt_domain_interface_addresses" "web_1" {
  domain = libvirt_domain.web_1.name
  source = "lease"
}

# ---------------------------------------------------------------- web-2: fixed address
# (DHCP reservation)

resource "libvirt_volume" "web_2_disk" {
  name     = "${var.name}-web-2-disk.qcow2"
  pool     = "default"
  capacity = 10 * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }

  backing_store = {
    path   = var.base_image
    format = { type = "qcow2" }
  }
}

resource "libvirt_cloudinit_disk" "web_2" {
  name = "${var.name}-web-2-init"

  user_data = templatefile("${path.module}/cloud-init.yaml", {
    ssh_public_key = trimspace(file("${path.module}/${var.ssh_public_key_file}"))
    hostname       = "web-2"
    data_disk      = true
  })
  meta_data = yamlencode({
    instance-id    = "${var.name}-web-2"
    local-hostname = "web-2"
  })
}

resource "libvirt_volume" "web_2_init" {
  name = "${var.name}-web-2-init.iso"
  pool = "default"

  create = { content = { url = libvirt_cloudinit_disk.web_2.path } }
}

resource "libvirt_domain" "web_2" {
  name        = "${var.name}-web-2"
  type        = "kvm"
  vcpu        = 2
  memory      = var.memory_mib
  memory_unit = "MiB"
  running     = true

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
        source = { file = { file = libvirt_volume.web_2_disk.path } }
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        source = { file = { file = libvirt_volume.data_2.path } }
        target = { dev = "vdb", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        source = { file = { file = libvirt_volume.web_2_init.path } }
        target = { dev = "sda", bus = "sata" }
      },
    ]

    interfaces = [
      {
        type   = "network"
        model  = { type = "virtio" }
        source = { network = { network = libvirt_network.lab.name } }

        # The same MAC address as the reservation in network.tf: that is how the network
        # knows this VM.
        mac = { address = var.web_2_mac }

        wait_for_ip = { source = "lease", network = "10.20.3.0/24" }
      },
    ]

    # A serial console: `virsh console` shows the boot messages and the login prompt.
    consoles = [{ target = { type = "serial", port = 0 } }]

    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
  }
}

data "libvirt_domain_interface_addresses" "web_2" {
  domain = libvirt_domain.web_2.name
  source = "lease"
}
