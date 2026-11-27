# TYPE HERE (4): the output vm_name: description and value

# TYPE HERE (2): the header and the description of the output vm_ip
  value = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}
