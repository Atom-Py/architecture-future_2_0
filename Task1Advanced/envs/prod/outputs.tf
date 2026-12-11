output "instance_id" {
  value = module.vm_module.instance_id
}

output "instance_name" {
  value = module.vm_module.instance_name
}

output "fqdn" {
  value = module.vm_module.fqdn
}

output "internal_ip" {
  value = module.vm_module.internal_ip
}

output "external_ip" {
  value = module.vm_module.external_ip
}

output "network_id" {
  value = module.vm_module.network_id
}

output "subnet_id" {
  value = module.vm_module.subnet_id
}

output "boot_disk_id" {
  value = module.vm_module.boot_disk_id
}

output "data_disk_id" {
  value = module.vm_module.data_disk_id
}
