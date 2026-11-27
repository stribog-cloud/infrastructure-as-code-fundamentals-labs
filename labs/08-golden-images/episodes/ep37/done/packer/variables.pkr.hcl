# The inputs of the template, like the variables of an OpenTofu folder.
variable "version" {
  description = "Image version, in the file name. A new build gets a new number."
  type        = string
  default     = "1"
}

variable "cloud_image" {
  description = "The Ubuntu 26.04 cloud image from unit 1 (setup/03-ubuntu-image.sh)"
  type        = string
  default     = "file:///var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img"
}

# The SHA256 of the image file: the same value setup/03-ubuntu-image.sh checks (build
# release-20261108). Packer refuses an image whose checksum differs.
variable "cloud_image_checksum" {
  description = "SHA256 of the Ubuntu cloud image file"
  type        = string
  default     = "7b90593f5532b49b7e3fe3d2743f0d1f0d822e5b07cebcd8e00c0df8069ecab9"
}

variable "ssh_timeout" {
  description = "How long Packer waits for ssh on the build machine"
  type        = string
  default     = "5m"
}
