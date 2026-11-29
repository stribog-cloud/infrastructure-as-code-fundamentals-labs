# The VM disk: a thin 10 GiB layer on top of the read-only Ubuntu image.
resource "libvirt_volume" "disk" {
  # TYPE HERE (8): the volume: name, pool, size, format, backing file
  # names: name = "${var.name}-disk.qcow2"
  # names: pool = "default"
  # names: capacity = 10 * 1024 * 1024 * 1024
  # hint: capacity is in bytes: 10 * 1024 * 1024 * 1024 is 10 GiB
  # shape: target = { format = { type = "qcow2" } }
  # shape: backing_store = { path = var.base_image, format = { type = "qcow2" } }
}

# cloud-init settings, packed into a small ISO that the VM reads on first boot.
resource "libvirt_cloudinit_disk" "init" {
  # TYPE HERE (8): the cloud-init disk: user data from the file and the key, meta data
  # names: name = "${var.name}-init"
  # shape: user_data = templatefile("${path.module}/cloud-init.yaml", { ... })
  # shape: ... holds ssh_public_key = trimspace(file(<the key file>))
  # hint: the key file is "${path.module}/${var.ssh_public_key_file}"
  # shape: meta_data = yamlencode({ instance-id = var.name, local-hostname = var.name })
}

resource "libvirt_volume" "init" {
  name = "${var.name}-init.iso"
  pool = "default"

  create = { content = { url = libvirt_cloudinit_disk.init.path } }
}

# The virtual machine: 2 vCPU, memory from the variable, on the default NAT network.
resource "libvirt_domain" "web" {
  name        = "${var.name}-web"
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
        # TYPE HERE (1): the file path of the VM disk
        # shape: source = { file = { file = libvirt_volume.disk.path } }
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        # TYPE HERE (1): the file path of the cloud-init ISO
        # shape: as the disk above, with libvirt_volume.init
        target = { dev = "sda", bus = "sata" }
      },
    ]

    interfaces = [
      {
        type   = "network"
        model  = { type = "virtio" }
        source = { network = { network = "default" } }

        # Wait until the network has given the VM an address, so the data source
        # below finds it (unit 2 uses the same line).
        wait_for_ip = { source = "lease" }
      },
    ]

    # A serial console: `virsh console` shows the boot messages and the login prompt.
    consoles = [{ target = { type = "serial", port = 0 } }]

    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
  }
}

# Ask libvirt which address the VM got.
data "libvirt_domain_interface_addresses" "web" {
  domain = libvirt_domain.web.name
  source = "lease"
}
