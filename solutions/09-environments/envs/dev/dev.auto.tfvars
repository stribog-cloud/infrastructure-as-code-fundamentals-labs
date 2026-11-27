# dev: one small web server (1 vCPU, 1 GiB) on its own network.
name       = "dev"
subnet     = "10.20.9.0/24"
web        = ["web-1", "web-2"]
memory_mib = 1024
vcpu       = 1
