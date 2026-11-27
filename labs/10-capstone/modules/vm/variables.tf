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

# Unit 10: a list of networks instead of one name. One network card for each entry, in
# this order. Unit 6's module took one name (network = "..."); a VM on one network is
# now networks = [{ name = "...", cidr = "..." }].
#   name  the libvirt network cidr  its address range: the module waits for an address
#   in it, and reports the address it got there mac   optional: a fixed MAC address, for
#   a DHCP reservation (unit 2); without it, libvirt picks one
variable "networks" {
  description = "The networks the VM is attached to: one card each, first card first"
  type = list(object({
    name = string
    cidr = string
    mac  = optional(string)
  }))

  validation {
    condition     = length(var.networks) >= 1
    error_message = "A VM needs at least one network."
  }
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
