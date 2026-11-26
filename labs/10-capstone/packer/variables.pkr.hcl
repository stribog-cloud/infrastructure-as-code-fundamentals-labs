# The inputs of the template, like the variables of an OpenTofu folder.
# Unit 10: version 3 is the default. Unit 8 built version 1 (nginx) and version 2 (nginx and tree); a new image gets
# a new number, and this one adds PostgreSQL.
variable "version" {
  description = "Image version, part of the file name; a new build gets a new number, an old one is never overwritten"
  type        = string
  default     = "3"
}

# Unit 10: the packages to bake in. Unit 8's template had nginx written into the install line; here it is a list.
variable "packages" {
  description = "Packages installed into the image"
  type        = list(string)
  default     = ["nginx", "postgresql"]
}

# The services those packages start, which the build switches off again (the Ansible roles switch them on).
variable "services_off" {
  description = "Services that are installed but must not start at boot until a role switches them on"
  type        = list(string)
  default     = ["nginx", "postgresql"]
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
