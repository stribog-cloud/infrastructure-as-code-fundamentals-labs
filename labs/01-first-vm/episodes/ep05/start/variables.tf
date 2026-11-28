variable "name" {
  # TYPE HERE (3): the variable name: description, type, default
  # names: description = "Prefix for every object this lab creates"
  # names: type        = string
  # names: default     = "first-vm"
}

variable "memory_mib" {
  description = "Memory of the VM, in MiB"
  # TYPE HERE (2): the type and the default
  # values: a number, 2048 (2 GiB in MiB, no quotes)
}

variable "base_image" {
  description = "Ubuntu cloud image, the read-only backing file of the VM disk"
  type        = string
  default     = "/var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the VM user"
  type        = string
  default     = "lab_key.pub"
}
