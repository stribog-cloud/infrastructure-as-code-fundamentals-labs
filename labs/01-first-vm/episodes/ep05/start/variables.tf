# TYPE HERE (5): the variable name: description, type, default

variable "memory_mib" {
  description = "Memory of the VM, in MiB"
  # TYPE HERE (2): the type and the default
}

variable "base_image" {
  description = "Ubuntu cloud image, the read-only backing file of the VM disk"
  type        = string
  default     = "/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user"
  type        = string
  default     = "lab_key.pub"
}
