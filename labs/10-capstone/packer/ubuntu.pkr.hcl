# A Packer template: it boots the Ubuntu cloud image once, installs the packages in
# var.packages, and saves the result as a new disk image, a "golden image" that every VM
# can start from. Unit 10: unit 8's template, with the package list in a variable
# (variables.pkr.hcl): nginx and PostgreSQL. The capstone's back network has no
# internet, so every machine must find its software in the image.

# Which plugin Packer needs. "packer init" downloads exactly this version.
packer {
  required_version = "= 1.16.3"

  required_plugins {
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = "= 1.1.8"
    }
  }
}

# The source: the machine Packer starts. Packer runs QEMU itself (no libvirt), so it
# needs /dev/kvm.
source "qemu" "ubuntu" {
  # Start from the cloud image itself (a ready disk), not from an installer ISO.
  # use_backing_file = false: the result is one standalone file, not a layer
  # on top of the cloud image.
  iso_url          = var.cloud_image
  iso_checksum     = "${var.cloud_image_site}/${var.cloud_image_release}/SHA256SUMS"
  disk_image       = true
  use_backing_file = false
  format           = "qcow2"
  disk_size        = "10G" # the same size as the disk of the lab VMs
  output_directory = "output-${var.version}"
  vm_name          = "golden-ubuntu-26.04-v${var.version}.qcow2"

  # Hardware of the build machine: KVM, your CPU's features, no window.
  accelerator = "kvm"
  cpu_model   = "host"
  cpus        = 2
  memory      = 2048
  headless    = true

  # How Packer gets in. A small disk labelled "cidata" is attached; cloud-init reads it
  # on boot and creates the user "packer" with a throwaway key (the same seed idea as
  # the lab VMs).
  cd_label = "cidata"
  cd_content = {
    "meta-data" = "instance-id: packer-build\n"
    "user-data" = templatefile("${path.root}/seed-user-data.pkrtpl", {
      pubkey = trimspace(file("${path.root}/build_key.pub"))
    })
  }
  communicator         = "ssh"
  ssh_username         = "packer"
  ssh_private_key_file = "${path.root}/build_key"

  # The last command of the build, run as the user "packer": delete that user and the
  # sudo rule cloud-init made for it, then power off cleanly. (An empty shutdown_command
  # makes Packer pull the plug.)
  # LAB SHORTCUT: the build user has passwordless sudo until this command removes it.
  shutdown_command = <<-EOT
    sudo sh -c 'rm -f /etc/sudoers.d/90-cloud-init-users
    userdel --force --remove packer
    shutdown -P now'
  EOT
}

# The command that installs the packages, without any question asked.
locals {
  install = "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y"
}

# The build: what happens inside the machine, step by step.
build {
  sources = ["source.qemu.ubuntu"]

  # Step 1: wait for the first boot to finish, then bake in the packages. join() makes
  # one line of the list: ["nginx", "postgresql"] becomes "nginx postgresql".
  provisioner "shell" {
    inline = [
      "cloud-init status --wait",
      "sudo apt-get update",
      "${local.install} ${join(" ", var.packages)}",
    ]
  }

  # Step 1b (unit 10): installed, but switched off. Every machine gets the same image,
  # and a package starts its service when it is installed: without this, the database
  # would run nginx too, and the web servers PostgreSQL. The Ansible roles switch on
  # what each machine runs: nginx on lb and the web servers, PostgreSQL on db.
  provisioner "shell" {
    inline = ["sudo systemctl disable --now ${join(" ", var.services_off)}"]
  }

  # Step 2: make the image safe to clone. Without this, every VM started from it would
  # share one machine ID (and skip first-boot setup). "clean" resets what cloud-init
  # remembers.
  provisioner "shell" {
    inline = [
      "sudo apt-get clean",
      "sudo cloud-init clean --logs --machine-id --seed",
    ]
  }
}
