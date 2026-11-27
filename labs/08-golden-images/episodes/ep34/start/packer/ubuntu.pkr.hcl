# A Packer template: it boots the Ubuntu cloud image once, installs nginx in it, and
# saves the result as a new disk image, a "golden image" that every VM can start from.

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
# needs /dev/kvm. iso_url and iso_checksum name the cloud image; disk_image = true says
# it is a ready disk, not an installer ISO: the result is one standalone file
# (use_backing_file = false), not a layer on top of the cloud image. accelerator = "kvm"
# runs the build machine on the hardware. cd_label and cd_content make a small disk
# labelled "cidata": cloud-init reads it on the first boot and creates the user
# "packer" with a throwaway key (the same seed idea as the lab VMs). ssh_username and
# ssh_private_key_file are how Packer gets in.
source "qemu" "ubuntu" {
  iso_url          = var.cloud_image
  iso_checksum     = var.cloud_image_checksum
  disk_image       = true
  use_backing_file = false
  format           = "qcow2"
  disk_size        = "10G" # the same size as the disk of the lab VMs
  output_directory = "output-${var.version}"
  vm_name          = "golden-ubuntu-26.04-v${var.version}.qcow2"

  accelerator = "kvm"

  # Hardware of the build machine: your CPU's features, 2 CPUs, 2 GiB, no window.
  cpu_model = "host"
  cpus      = 2
  memory    = 2048
  headless  = true

  cd_label = "cidata"
  cd_content = {
    "meta-data" = "instance-id: packer-build\n"
    "user-data" = templatefile("${path.root}/seed-user-data.pkrtpl", {
      pubkey = trimspace(file("${path.root}/build_key.pub"))
    })
  }
  communicator = "ssh"
  ssh_timeout  = var.ssh_timeout

  ssh_username         = "packer"
  ssh_private_key_file = "${path.root}/build_key"

  # The last command of the build, run as the user "packer".
  # LAB SHORTCUT: the build user "packer" has passwordless sudo until the build ends.
  # The command deletes that user and the sudo rule cloud-init made for it, then powers
  # off cleanly (an empty shutdown_command makes Packer pull the plug). A real build
  # user is removed the same way, and its key is not reused.
  shutdown_command = <<-EOT
    sudo sh -c 'rm -f /etc/sudoers.d/90-cloud-init-users
    userdel --force --remove packer
    shutdown -P now'
  EOT
}

# The build: what happens inside the machine, step by step.
build {
  sources = ["source.qemu.ubuntu"]

  # Step 1: wait for the first boot to finish, then bake in nginx.
  provisioner "shell" {
    inline = [
      # TYPE HERE (1): three commands: wait for cloud-init, update, install nginx
      # values: "cloud-init status --wait", "sudo apt-get update",
      # values: "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y nginx",
      # hint: one quoted command a line, each with a comma at the end
    ]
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
