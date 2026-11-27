# The inputs of the module: everything that can differ between one VM and the next. The
# root module gives each one a value in its module block. A variable with a default is
# optional; one without a default must be given.
variable "name" {
  # TYPE HERE (1): the input name: description and type, no default
  # names: description (your own words), type = string
  # hint: no default: the root module must give every VM its name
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
  description = "Cloud image used as the read-only backing file of the VM disk"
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
