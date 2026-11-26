# Checks the settings of the prod environment, with no VM and no network created: a plan against a mock provider.
# The same kind of file as envs/dev/tests/dev.tftest.hcl, with prod's numbers. Run it in this folder:  tofu test

mock_provider "libvirt" {}

variables {
  ssh_public_key_file = "tests/fake_key.pub"
}

run "prod_has_two_web_servers" {
  command = plan

  assert {
    condition     = keys(output.web_ips) == ["web-1", "web-2"]
    error_message = "prod must have two web servers, web-1 and web-2"
  }
}

run "prod_is_bigger_than_dev" {
  command = plan

  assert {
    condition     = output.settings.memory_mib == 2048 && output.settings.vcpu == 2
    error_message = "prod web servers must have 2 GiB of memory and 2 vCPUs"
  }
}

run "prod_names_start_with_prod" {
  command = plan

  assert {
    condition     = output.network_name == "prod-net"
    error_message = "every prod object must start with prod-, so it can never be confused with dev"
  }
}

run "prod_has_its_own_subnet" {
  command = plan

  assert {
    condition     = output.settings.subnet == "10.20.19.0/24"
    error_message = "prod must use 10.20.19.0/24 (dev uses 10.20.9.0/24: two environments must not overlap)"
  }
}

# The two environments must not share a network. This one reads dev's settings file and compares the subnet in it with
# prod's: regex() picks out the text between the quotes after "subnet =".
run "prod_does_not_overlap_dev" {
  command = plan

  assert {
    condition     = regex("subnet\\s*=\\s*\"([^\"]+)\"", file("../dev/dev.auto.tfvars"))[0] != output.settings.subnet
    error_message = "prod and dev must use different subnets"
  }
}
