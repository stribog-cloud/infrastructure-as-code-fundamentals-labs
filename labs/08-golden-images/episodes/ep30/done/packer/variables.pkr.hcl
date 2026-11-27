# The inputs of the template, like the variables of an OpenTofu folder.
variable "version" {
  description = "Image version, in the file name. A new build gets a new number."
  type        = string
  default     = "1"
}

variable "cloud_image" {
  description = "The Ubuntu 26.04 cloud image from unit 1 (setup/03-ubuntu-image.sh)"
  type        = string
  default     = "file:///var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

# The dated release folder that setup/03-ubuntu-image.sh downloads from (the moving
# "release/" folder changes every few weeks). Its checksum list names the image file.
variable "cloud_image_release" {
  description = "Ubuntu's dated release folder; Packer reads SHA256SUMS in it"
  type        = string
  default     = "https://cloud-images.ubuntu.com/releases/26.04/release-20261108"
}

locals {
  cloud_image_checksum = "file:${var.cloud_image_release}/SHA256SUMS"
}

variable "ssh_timeout" {
  description = "How long Packer waits for ssh on the build machine"
  type        = string
  default     = "5m"
}
