cloud_id  = "<cloud-id>"
folder_id = "<dev-folder-id>"
zone      = "ru-central1-a"

vm_name       = "future-dev-vm"
cores         = 2
memory        = 2
core_fraction = 20
preemptible   = true

boot_disk_size = 20
boot_disk_type = "network-hdd"
data_disk_size = 20
data_disk_type = "network-hdd"

subnet_id           = "<dev-subnet-id>"
nat                 = true
ssh_public_key_path = "~/.ssh/id_ed25519.pub"

labels = {
  env = "dev"
}
