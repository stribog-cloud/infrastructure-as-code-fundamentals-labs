variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "storage"
}

variable "memory_mib" {
  description = "Memory of each VM, in MiB"
  type        = number
  default     = 1024
}

variable "data_disk_gib" {
  description = "Size of web-1's data disk, in GiB. It sets the size at creation; growing it later is done with virsh blockresize"
  type        = number
  default     = 2
}

variable "web_2_mac" {
  description = "MAC address of web-2: the network's DHCP reservation and web-2's network card must agree"
  type        = string
  default     = "52:54:00:20:03:0a"
}

variable "base_image" {
  description = "Ubuntu cloud image, the read-only backing file of the VM disks"
  type        = string
  default     = "/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user"
  type        = string
  default     = "lab_key.pub"
}
