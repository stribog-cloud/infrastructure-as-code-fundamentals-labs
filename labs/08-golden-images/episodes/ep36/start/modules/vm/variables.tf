# The inputs of the module: everything that can differ between one VM and the next. The
# root module gives each one a value in its module block. A variable with a default is
# optional; one without a default must be given.
variable "name" {
  description = "Name of the VM in libvirt; the names of its disks start with it too"
  type        = string
}

variable "hostname" {
  description = "Host name inside the VM; also its name in the network's DNS"
  type        = string
}

variable "network" {
  description = "Name of the libvirt network the VM is attached to"
  type        = string
}

variable "user_data" {
  description = "The cloud-init user-data text: what the VM does on its first boot"
  type        = string
}

variable "base_image" {
  # The read-only backing file of the VM disk: a cloud image or a golden image.
  description = "Disk image the VM disk starts from"
  type        = string
}

variable "memory_mib" {
  description = "Memory in MiB"
  type        = number
  default     = 1024
}

variable "vcpu" {
  description = "Number of virtual CPUs"
  type        = number
  default     = 2
}

variable "disk_gib" {
  description = "Size of the VM disk in GiB"
  type        = number
  default     = 10
}
