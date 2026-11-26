variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "golden"
}

# The web servers: one module copy, so one VM, for every name in this set (as in unit 5).
# set(string): a collection of names, each at most once, in no order. for_each needs a set (or a map), not a list.
variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)
  default     = ["web-1", "web-2"]

  # A rule the value must follow. If it does not, plan and apply stop with the error message, before anything is built.
  validation {
    condition     = length(var.web) >= 1 && length(var.web) <= 4
    error_message = "The fleet must have 1 to 4 web servers: this lab host has room for at most 4."
  }
}

variable "memory_mib" {
  description = "Memory of each web server, in MiB"
  type        = number
  default     = 1024
}

# Unit 8: the VMs start from the golden image that Packer built (packer/), not from the plain Ubuntu cloud image.
# A new image gets a new file name (v2, v3...): change this default to move the fleet to it. The plain cloud image is
# still there: -var base_image=/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img
variable "base_image" {
  description = "Disk image the VM disks start from: the read-only backing file of every VM disk"
  type        = string
  default     = "/var/lib/libvirt/images/golden-ubuntu-26.04-v1.qcow2"
}

# The cloud-init file every VM gets. The timing runs swap it for one of the files in timing/ with
# -var cloud_init_file=timing/cloud-init-at-boot.yaml
variable "cloud_init_file" {
  description = "cloud-init file for the VMs, relative to this folder"
  type        = string
  default     = "cloud-init.yaml"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user"
  type        = string
  default     = "lab_key.pub"
}
