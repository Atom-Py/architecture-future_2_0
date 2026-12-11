cloud_id  = "<cloud-id>"
folder_id = "<prod-folder-id>"
zone      = "ru-central1-d"

vm_name       = "future-prod-vm"
cores         = 4
memory        = 8
core_fraction = 100
preemptible   = false

boot_disk_size = 30
boot_disk_type = "network-ssd"
data_disk_size = 100
data_disk_type = "network-ssd"

subnet_id           = "<prod-subnet-id>"
nat                 = false
ssh_public_key_path = "~/.ssh/id_ed25519.pub"

labels = {
  env = "prod"
}
