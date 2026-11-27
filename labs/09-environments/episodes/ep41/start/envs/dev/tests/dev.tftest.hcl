# Checks the settings of the dev environment, with no VM and no network created: a plan
# against a mock provider.
# tofu test reads dev.auto.tfvars by itself, so these are the real dev settings. Run it
# in this folder:  tofu test
# If someone changes a value in dev.auto.tfvars by mistake, a run below fails and says
# what is wrong.

# A mock provider replaces libvirt for the whole file: nothing is sent to libvirt, every
# attribute it would have filled in gets a made-up value. It checks the shape of what
# the code asks for, not whether libvirt accepts it.
# TYPE HERE (1): the mock provider
# shape: mock_provider "libvirt" {} (one line: the block is empty)

# The lab's real public key is not needed (and may not exist, for example on a build
# server): a fake one.
variables {
  # TYPE HERE (2): the fake key
  # values: ssh_public_key_file = "tests/fake_key.pub"
}

# command = plan works out what would be built and builds nothing.
run "dev_has_one_web_server" {
  # TYPE HERE (3): a plan, not an apply
  # values: command = plan

  assert {
    # TYPE HERE (4): the check: exactly one web server, web-1
    # shape: condition = keys(output.web_ips) == ["web-1"]
    # shape: error_message = "<a sentence: dev must have exactly one web server>"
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
