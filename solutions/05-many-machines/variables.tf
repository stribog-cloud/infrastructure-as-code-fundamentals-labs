variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "fleet"
}

# The fleet: one VM for every name in this set. Change the set to grow or shrink the
# fleet. set(string): a collection of names, each at most once, in no order. for_each
# needs a set (or a map), not a list. The validation rule is a condition the value
# must meet. If it does not, plan and apply stop with the error message, before
# anything is built.
variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)
  default     = ["web-1", "web-2"]

  validation {
    condition     = length(var.web) >= 1 && length(var.web) <= 3
    error_message = "The fleet must have 1 to 3 web servers: this host fits at most 3."
  }
}

variable "memory_mib" {
  description = "Memory of each VM, in MiB"
  type        = number
  default     = 1024

  validation {
    condition     = var.memory_mib >= 512 && var.memory_mib <= 4096
    error_message = "Memory must be 512 to 4096 MiB: the host fits at most four VMs."
  }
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
