variable "name" {
  description = "Имя ВМ, также hostname и префикс имени подключаемого диска"
  type        = string
}

variable "zone" {
  description = "Зона доступности, должна совпадать с зоной подсети"
  type        = string
}

variable "platform_id" {
  description = "Платформа ВМ"
  type        = string
  default     = "standard-v3"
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
  default     = 100
}

variable "preemptible" {
  description = "Прерываемая ВМ"
  type        = bool
  default     = false
}

variable "image_family" {
  description = "Семейство образа загрузочного диска"
  type        = string
  default     = "ubuntu-2404-lts"
}

variable "boot_disk_size" {
  description = "Размер загрузочного диска, ГБ"
  type        = number
  default     = 20
}

variable "boot_disk_type" {
  description = "Тип загрузочного диска"
  type        = string
  default     = "network-hdd"
}

variable "data_disk_size" {
  description = "Размер подключаемого диска, ГБ"
  type        = number
}

variable "data_disk_type" {
  description = "Тип подключаемого диска"
  type        = string
  default     = "network-hdd"
}

variable "subnet_id" {
  description = "ID существующей подсети. Если не задан, модуль создаёт сеть и подсеть"
  type        = string
  default     = null
}

variable "subnet_cidr" {
  description = "CIDR подсети, которую создаёт модуль, если subnet_id не задан"
  type        = string
  default     = null

  validation {
    condition     = (var.subnet_cidr == null) != (var.subnet_id == null)
    error_message = "Задайте ровно один параметр: subnet_id существующей подсети или subnet_cidr новой."
  }
}

variable "nat" {
  description = "Выдать публичный IP через NAT"
  type        = bool
  default     = false
}

variable "ssh_user" {
  description = "Пользователь, для которого добавляется SSH-ключ"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key" {
  description = "Публичный SSH-ключ"
  type        = string
}

variable "labels" {
  description = "Метки ВМ и подключаемого диска"
  type        = map(string)
  default     = {}
}
