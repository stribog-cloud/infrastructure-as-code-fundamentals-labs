variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "cap"
}

# The web servers: one module copy, so one VM, for every name in this set (as in unit
# 5).
variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)
  # TYPE HERE (1): the web servers: add the third web server to the default
  # shape: default = ["web-1", "web-2", "web-3"]

  validation {
    condition     = length(var.web) >= 1 && length(var.web) <= 3
    error_message = "The capstone has 1 to 3 web servers: the host has room for 5 VMs."
  }
}

variable "memory_mib" {
  description = "Memory of the load balancer and of each web server, in MiB"
  type        = number
  default     = 1024
}

variable "db_memory_mib" {
  description = "Memory of the database, in MiB: PostgreSQL gets more room than nginx"
  type        = number
  default     = 2048
}

# Fixed MAC addresses for the two DHCP reservations in network.tf (unit 2): the network
# knows the machine by its MAC. 52:54:00 is the start every libvirt MAC address has; the
# rest is ours, and must be different for each card.
variable "lb_mac" {
  # The front network's DHCP reservation for 10.20.10.10 uses this MAC address.
  description = "MAC address of the load balancer's front card"
  type        = string
  default     = "52:54:00:20:10:0a"
}

variable "db_mac" {
  # The back network's DHCP reservation for 10.20.110.20 uses this MAC address.
  description = "MAC address of the database's card"
  type        = string
  default     = "52:54:00:20:6e:14"
}

# The golden image every machine starts from. The back network has no internet, so
# nothing can be installed there after boot: every package must already be in the image.
# Version 3 has nginx and PostgreSQL (packer/ubuntu.pkr.hcl).
variable "base_image" {
  description = "Disk image every VM disk starts from (its read-only backing file)"
  type        = string
  default     = "/var/lib/libvirt/images/golden-ubuntu-26.04-v3.qcow2"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user"
  type        = string
  default     = "lab_key.pub"
}
