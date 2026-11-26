variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "state"
}

# The web servers: one module copy, so one VM, for every name in this set (as in unit 5).
# set(string): a collection of names, each at most once, in no order. for_each needs a set (or a map), not a list.
variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)
  default     = ["web-1", "web-2"]

  # A rule the value must follow. If it does not, plan and apply stop with the error message, before anything is built.
  validation {
    condition     = length(var.web) >= 1 && length(var.web) <= 4
    error_message = "The fleet must have 1 to 4 web servers: this lab host has room for at most 4."
  }
}

variable "memory_mib" {
  description = "Memory of each web server, in MiB"
  type        = number
  default     = 1024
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
