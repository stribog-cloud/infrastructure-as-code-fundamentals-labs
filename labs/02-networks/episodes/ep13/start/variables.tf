variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "networks"
}

variable "memory_mib" {
  description = "Memory of each VM, in MiB"
  type        = number
  default     = 1024
}

variable "web_2_mac" {
  # TYPE HERE (3): the variable web_2_mac: description, type, default
  # hint: the description is in your own words
  # names: type = string
  # names: default = "52:54:00:20:02:0a"
  # hint: that is the MAC address of web-2's card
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
