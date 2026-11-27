output "network_name" {
  description = "Name of the virtual network"
  value       = libvirt_network.lab.name
}

output "web_1_ip" {
  description = "IPv4 address of web-1 (from the DHCP range)"
  value = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web_1.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}

output "web_2_ip" {
  description = "IPv4 address of web-2 (the DHCP reservation)"
  value = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web_2.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}

output "data_volume_path" {
  description = "File of web-1's data disk on the host"
  value       = libvirt_volume.data.path
}
