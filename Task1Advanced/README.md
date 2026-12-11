# Задание 1. Модульная инфраструктура для нескольких сред

Переиспользуемый модуль Terraform `vm_module` для Yandex Cloud и три окружения: `dev`, `stage` и `prod`. Окружения
используют один и тот же модуль и отличаются только своим `.tfvars`.

```text
Task1Advanced/
├── modules/
│   └── vm/
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
└── envs/
    ├── dev/
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── dev.tfvars
    ├── stage/
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── stage.tfvars
    └── prod/
        ├── main.tf
        ├── variables.tf
        ├── outputs.tf
        └── prod.tfvars
```

## Что делает модуль

Модуль `modules/vm` создаёт:

- ВМ `yandex_compute_instance` с загрузочным диском из образа Ubuntu 24.04 LTS (`data.yandex_compute_image` по
  семейству образа);
- подключаемый диск `yandex_compute_disk`, который подключается к ВМ как `secondary_disk` с именем устройства `data`;
- сеть: если задан `subnet_cidr`, модуль создаёт сеть `yandex_vpc_network` и подсеть `yandex_vpc_subnet` в зоне ВМ.
  Если задан `subnet_id`, ВМ подключается к существующей подсети. Задаётся ровно один из двух параметров, иначе
  Terraform остановится с ошибкой проверки;
- сетевой интерфейс ВМ в этой подсети, публичный IP через NAT по флагу `nat`;
- SSH-доступ: ключ записывается в metadata `ssh-keys` для пользователя `ssh_user`.

В модуле нет значений окружений: имя, зона, размеры, подсеть, ключ и метки приходят через переменные. Значения по
умолчанию заданы только для параметров, которые не зависят от окружения: платформа, семейство образа, пользователь.

## Параметры модуля

| Переменная | Тип | По умолчанию | Описание |
| :- | :- | :- | :- |
| `name` | `string` | обязательная | Имя ВМ, `hostname` и префикс имён диска `<name>-data`, сети `<name>-net` и подсети `<name>-subnet` |
| `zone` | `string` | обязательная | Зона доступности, должна совпадать с зоной подсети |
| `platform_id` | `string` | `standard-v3` | Платформа ВМ |
| `cores` | `number` | обязательная | Количество ядер (vCPU) |
| `memory` | `number` | обязательная | Объём RAM, ГБ |
| `core_fraction` | `number` | `100` | Гарантированная доля vCPU, % |
| `preemptible` | `bool` | `false` | Прерываемая ВМ |
| `image_family` | `string` | `ubuntu-2404-lts` | Семейство образа загрузочного диска |
| `boot_disk_size` | `number` | `20` | Размер загрузочного диска, ГБ |
| `boot_disk_type` | `string` | `network-hdd` | Тип загрузочного диска |
| `data_disk_size` | `number` | обязательная | Размер подключаемого диска, ГБ |
| `data_disk_type` | `string` | `network-hdd` | Тип подключаемого диска |
| `subnet_id` | `string` | `null` | ID существующей подсети. Не задаётся, если задан `subnet_cidr` |
| `subnet_cidr` | `string` | `null` | CIDR подсети, которую создаёт модуль. Не задаётся, если задан `subnet_id` |
| `nat` | `bool` | `false` | Выдать публичный IP через NAT |
| `ssh_user` | `string` | `ubuntu` | Пользователь для SSH-ключа |
| `ssh_public_key` | `string` | обязательная | Публичный SSH-ключ |
| `labels` | `map(string)` | `{}` | Метки ВМ и подключаемого диска |

## Выходы модуля

| Выход | Описание |
| :- | :- |
| `instance_id` | ID ВМ |
| `instance_name` | Имя ВМ |
| `fqdn` | Внутреннее FQDN |
| `internal_ip` | Внутренний IP-адрес |
| `external_ip` | Публичный IP-адрес, `null` при `nat = false` |
| `network_id` | ID сети, созданной модулем, `null` при существующей подсети |
| `subnet_id` | ID подсети ВМ |
| `boot_disk_id` | ID загрузочного диска |
| `data_disk_id` | ID подключаемого диска |

Окружения выводят те же значения через `module.vm_module`.

## Окружения

Каждое окружение вызывает модуль как `module "vm_module"` с `source = "../../modules/vm"`. Окружения разнесены по
отдельным каталогам Yandex Cloud (`folder_id`), модуль создаёт в каждом свою сеть и подсеть.

| Параметр | `dev` | `stage` | `prod` |
| :- | :-: | :-: | :-: |
| Зона | `ru-central1-a` | `ru-central1-b` | `ru-central1-d` |
| Ядра | 2 | 2 | 4 |
| RAM, ГБ | 2 | 4 | 8 |
| Доля vCPU, % | 20 | 50 | 100 |
| Прерываемая | да | да | нет |
| Загрузочный диск | 20 ГБ, `network-hdd` | 20 ГБ, `network-ssd` | 30 ГБ, `network-ssd` |
| Подключаемый диск | 20 ГБ, `network-hdd` | 50 ГБ, `network-ssd` | 100 ГБ, `network-ssd` |
| Подсеть | `10.10.0.0/24` | `10.20.0.0/24` | `10.30.0.0/24` |
| Публичный IP | да | да | нет, доступ через бастион или VPN |

## Запуск

Нужны Terraform 1.9 или новее, существующий каталог для каждого окружения и публичный SSH-ключ.

1. Подставить в `envs/<окружение>/<окружение>.tfvars` значения `cloud_id`, `folder_id` и при необходимости путь к
   ключу `ssh_public_key_path`. Чтобы подключить ВМ к существующей подсети вместо новой, заменить `subnet_cidr` на
   `subnet_id`. Подсеть должна быть в зоне, указанной в `zone`.

2. Передать токен через переменную окружения, в файлы он не записывается:

   ```bash
   export YC_TOKEN=$(yc iam create-token)
   ```

3. Если `registry.terraform.io` недоступен, указать зеркало провайдеров Yandex Cloud в `~/.terraformrc`:

   ```hcl
   provider_installation {
     network_mirror {
       url     = "https://terraform-mirror.yandexcloud.net/"
       include = ["registry.terraform.io/*/*"]
     }
     direct {
       exclude = ["registry.terraform.io/*/*"]
     }
   }
   ```

4. Применить окружение:

   ```bash
   cd envs/dev
   terraform init
   terraform plan -var-file=dev.tfvars
   terraform apply -var-file=dev.tfvars
   ```

   ```bash
   cd envs/stage
   terraform init
   terraform plan -var-file=stage.tfvars
   terraform apply -var-file=stage.tfvars
   ```

   ```bash
   cd envs/prod
   terraform init
   terraform plan -var-file=prod.tfvars
   terraform apply -var-file=prod.tfvars
   ```

5. Посмотреть выходы: `terraform output`. Удалить ресурсы окружения:
   `terraform destroy -var-file=<окружение>.tfvars`.

State каждого окружения хранится в своём каталоге `envs/<окружение>`, поэтому окружения не влияют друг на друга. Файлы
state и `.terraform/` исключены из репозитория в `.gitignore`. Удалённое хранение state сделано в задании 2.
