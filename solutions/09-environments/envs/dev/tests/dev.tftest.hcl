# Checks the settings of the dev environment, with no VM and no network created: a plan
# against a mock provider.
# tofu test reads dev.auto.tfvars by itself, so these are the real dev settings. Run it
# in this folder:  tofu test
# If someone changes a value in dev.auto.tfvars by mistake, a run below fails and says
# what is wrong.

# A mock provider replaces libvirt for the whole file: nothing is sent to libvirt, every
# attribute it would have filled in gets a made-up value. It checks the shape of what
# the code asks for, not whether libvirt accepts it.
mock_provider "libvirt" {}

# The lab's real public key is not needed (and may not exist, for example on a build
# server): a fake one.
variables {
  ssh_public_key_file = "tests/fake_key.pub"
}

# command = plan works out what would be built and builds nothing.
run "dev_has_two_web_servers" {
  command = plan

  assert {
    condition     = keys(output.web_ips) == ["web-1", "web-2"]
    error_message = "dev must have two web servers, web-1 and web-2"
  }
}

run "dev_is_small" {
  command = plan

  assert {
    condition     = output.settings.memory_mib == 1024 && output.settings.vcpu == 1
    error_message = "dev web servers must have 1 GiB of memory and 1 vCPU"
  }
}

run "dev_names_start_with_dev" {
  command = plan

  assert {
    condition     = output.network_name == "dev-net"
    error_message = "every dev object must start with dev-, never mistaken for prod"
  }
}

run "dev_has_its_own_subnet" {
  command = plan

  assert {
    condition     = output.settings.subnet == "10.20.9.0/24"
    error_message = "dev must use 10.20.9.0/24 and prod 10.20.19.0/24: no overlap"
  }
}

# A guard on cost: dev is a small environment. This run fails if anyone gives dev more
# than three web servers (the other runs ask for exact values and would not notice).
run "dev_has_at_most_three_web_servers" {
  command = plan

  assert {
    condition     = length(output.settings.web) <= 3
    error_message = "dev must not have more than three web servers"
  }
}
