cloud_id  = "<cloud-id>"
folder_id = "<stage-folder-id>"
zone      = "ru-central1-b"

vm_name       = "future-stage-vm"
cores         = 2
memory        = 4
core_fraction = 50
preemptible   = true

boot_disk_size = 20
boot_disk_type = "network-ssd"
data_disk_size = 50
data_disk_type = "network-ssd"

subnet_id           = "<stage-subnet-id>"
nat                 = true
ssh_public_key_path = "~/.ssh/id_ed25519.pub"

labels = {
  env = "stage"
}
