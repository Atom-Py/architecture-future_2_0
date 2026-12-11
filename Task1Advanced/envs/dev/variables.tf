variable "cloud_id" {
  description = "ID облака"
  type        = string
}

variable "folder_id" {
  description = "ID каталога окружения"
  type        = string
}

variable "zone" {
  description = "Зона доступности"
  type        = string
}

variable "vm_name" {
  description = "Имя ВМ"
  type        = string
}

variable "cores" {
  description = "Количество vCPU"
  type        = number
}

variable "memory" {
  description = "Объём RAM, ГБ"
  type        = number
}

variable "core_fraction" {
  description = "Гарантированная доля vCPU, %"
  type        = number
}

variable "preemptible" {
  description = "Прерываемая ВМ"
  type        = bool
}

variable "boot_disk_size" {
  description = "Размер загрузочного диска, ГБ"
  type        = number
}

variable "boot_disk_type" {
  description = "Тип загрузочного диска"
  type        = string
}

variable "data_disk_size" {
  description = "Размер подключаемого диска, ГБ"
  type        = number
}

variable "data_disk_type" {
  description = "Тип подключаемого диска"
  type        = string
}

variable "subnet_id" {
  description = "ID существующей подсети окружения"
  type        = string
  default     = null
}

variable "subnet_cidr" {
  description = "CIDR подсети, которую создаёт модуль"
  type        = string
  default     = null
}

variable "nat" {
  description = "Выдать публичный IP через NAT"
  type        = bool
}

variable "ssh_public_key_path" {
  description = "Путь к публичному SSH-ключу"
  type        = string
}

variable "labels" {
  description = "Метки ВМ и подключаемого диска"
  type        = map(string)
}
