# prod: two web servers, each bigger (2 vCPUs, 2 GiB), on a network of their own.
name       = "prod"
subnet     = "10.20.19.0/24"
web        = ["web-1", "web-2"]
memory_mib = 2048
vcpu       = 2
