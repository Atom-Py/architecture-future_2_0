terraform {
  required_version = ">= 1.9"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = ">= 0.130"
    }
  }
}

locals {
  create_network = var.subnet_id == null
  subnet_id      = local.create_network ? yandex_vpc_subnet.this[0].id : var.subnet_id
}

data "yandex_compute_image" "this" {
  family = var.image_family
}

resource "yandex_vpc_network" "this" {
  count  = local.create_network ? 1 : 0
  name   = "${var.name}-net"
  labels = var.labels
}

resource "yandex_vpc_subnet" "this" {
  count          = local.create_network ? 1 : 0
  name           = "${var.name}-subnet"
  zone           = var.zone
  network_id     = yandex_vpc_network.this[0].id
  v4_cidr_blocks = [var.subnet_cidr]
  labels         = var.labels
}

resource "yandex_compute_disk" "data" {
  name   = "${var.name}-data"
  zone   = var.zone
  type   = var.data_disk_type
  size   = var.data_disk_size
  labels = var.labels
}

resource "yandex_compute_instance" "this" {
  name                      = var.name
  hostname                  = var.name
  platform_id               = var.platform_id
  zone                      = var.zone
  labels                    = var.labels
  allow_stopping_for_update = true

  resources {
    cores         = var.cores
    memory        = var.memory
    core_fraction = var.core_fraction
  }

  scheduling_policy {
    preemptible = var.preemptible
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.this.id
      size     = var.boot_disk_size
      type     = var.boot_disk_type
    }
  }

  secondary_disk {
    disk_id     = yandex_compute_disk.data.id
    device_name = "data"
  }

  network_interface {
    subnet_id = local.subnet_id
    nat       = var.nat
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${chomp(var.ssh_public_key)}"
  }
}
