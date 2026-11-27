variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "first-vm"
}

variable "memory_mib" {
  description = "Memory of the VM, in MiB"
  type        = number
  default     = 2048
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
