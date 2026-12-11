terraform {
  required_version = ">= 1.9"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "~> 0.263"
    }
  }
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.zone
}

module "vm_module" {
  source = "../../modules/vm"

  name           = var.vm_name
  zone           = var.zone
  cores          = var.cores
  memory         = var.memory
  core_fraction  = var.core_fraction
  preemptible    = var.preemptible
  boot_disk_size = var.boot_disk_size
  boot_disk_type = var.boot_disk_type
  data_disk_size = var.data_disk_size
  data_disk_type = var.data_disk_type
  subnet_id      = var.subnet_id
  subnet_cidr    = var.subnet_cidr
  nat            = var.nat
  ssh_public_key = file(pathexpand(var.ssh_public_key_path))
  labels         = var.labels
}
