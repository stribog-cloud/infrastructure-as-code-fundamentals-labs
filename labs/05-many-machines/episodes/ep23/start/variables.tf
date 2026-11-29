variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "fleet"
}

# The fleet: one VM for every name in this set. Change the set to grow or shrink the
# fleet. set(string): a collection of names, each at most once, in no order. for_each
# needs a set (or a map), not a list.
variable "web" {
  # TYPE HERE (3): the description, the set type, the default
  # hint: the description is in your own words
  # names: type = set(string)
  # names: default = ["web-1", "web-2"]
}

variable "memory_mib" {
  description = "Memory of each VM, in MiB"
  type        = number
  default     = 1024
}

variable "base_image" {
  description = "Ubuntu cloud image, the read-only backing file of the VM disks"
  type        = string
  default     = "/var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user"
  type        = string
  default     = "lab_key.pub"
}
