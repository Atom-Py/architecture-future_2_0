output "instance_id" {
  description = "ID ВМ"
  value       = yandex_compute_instance.this.id
}

output "instance_name" {
  description = "Имя ВМ"
  value       = yandex_compute_instance.this.name
}

output "fqdn" {
  description = "Внутреннее FQDN ВМ"
  value       = yandex_compute_instance.this.fqdn
}

output "internal_ip" {
  description = "Внутренний IP-адрес"
  value       = yandex_compute_instance.this.network_interface[0].ip_address
}

output "external_ip" {
  description = "Публичный IP-адрес, null без NAT"
  value       = var.nat ? yandex_compute_instance.this.network_interface[0].nat_ip_address : null
}

output "network_id" {
  description = "ID сети, созданной модулем, null при существующей подсети"
  value       = local.create_network ? yandex_vpc_network.this[0].id : null
}

output "subnet_id" {
  description = "ID подсети ВМ"
  value       = local.subnet_id
}

output "boot_disk_id" {
  description = "ID загрузочного диска"
  value       = yandex_compute_instance.this.boot_disk[0].disk_id
}

output "data_disk_id" {
  description = "ID подключаемого диска"
  value       = yandex_compute_disk.data.id
}
