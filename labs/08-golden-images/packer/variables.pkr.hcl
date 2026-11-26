# The inputs of the template, like the variables of an OpenTofu folder.
variable "version" {
  description = "Image version, part of the file name; a new build gets a new number, an old one is never overwritten"
  type        = string
  default     = "1"
}

variable "cloud_image" {
  description = "The Ubuntu 26.04 cloud image that unit 1 put in libvirt's images folder (setup/03-ubuntu-image.sh)"
  type        = string
  default     = "file:///var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

variable "cloud_image_checksum" {
  description = "Ubuntu's published checksum list; Packer finds the line for the image's file name"
  type        = string
  default     = "file:https://cloud-images.ubuntu.com/releases/26.04/release/SHA256SUMS"
}
