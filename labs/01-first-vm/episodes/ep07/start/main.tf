# The VM disk: a thin 10 GiB layer on top of the read-only Ubuntu image.
# TYPE HERE (10): the volume: name, pool, size, format, backing file

# cloud-init settings, packed into a small ISO that the VM reads on first boot.
# TYPE HERE (10): the cloud-init disk: user data from the file and the key, meta data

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
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        # TYPE HERE (1): the file path of the cloud-init ISO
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
