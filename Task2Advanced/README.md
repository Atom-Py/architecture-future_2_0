# Задание 2. Интеграция с CI/CD и удалённым хранением состояния

> [!IMPORTANT]
> **Пайплайн CI/CD этого задания лежит в [`.github/workflows/terraform.yml`](../.github/workflows/terraform.yml)
> в корне репозитория.** GitHub Actions запускает workflow только из каталога `.github/workflows` в корне, поэтому файл
> не может лежать в `Task2Advanced`. Пайплайн разобран ниже, в разделе «Пайплайн».

Инфраструктура из задания 1 разворачивается через GitHub Actions. State каждого окружения хранится в бакете Yandex
Object Storage через backend `s3` с блокировкой, локально state не хранится.

```text
.github/workflows/terraform.yml     пайплайн: fmt, validate, init, plan, apply по подтверждению
Task2Advanced/
├── scripts/
│   └── bootstrap-backend.sh        подготовка бакета state, ключа KMS и сервисных аккаунтов
└── envs/
    ├── dev/
    │   ├── backend.tf              backend "s3", ключ state dev/terraform.tfstate
    │   ├── main.tf                 провайдер и вызов модуля из Task1Advanced
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── dev.tfvars
    ├── stage/                      то же, ключ stage/terraform.tfstate, stage.tfvars
    └── prod/                       то же, ключ prod/terraform.tfstate, prod.tfvars
```

Окружения вызывают модуль задания 1: `source = "../../../Task1Advanced/modules/vm"`. Код модуля не копируется.

## Удалённое хранение state

| Параметр `backend "s3"` | Значение | Зачем |
| :- | :- | :- |
| `endpoints.s3` | `https://storage.yandexcloud.net` | S3-совместимый API Yandex Object Storage |
| `region` | `ru-central1` | Регион Object Storage |
| `key` | `<окружение>/terraform.tfstate` | Свой объект state у каждого окружения |
| `use_lockfile` | `true` | Блокировка state, см. ниже |
| `skip_region_validation`, `skip_credentials_validation`, `skip_requesting_account_id`, `skip_s3_checksum` | `true` | Отключают проверки, специфичные для AWS. Набор взят из документации Yandex Cloud для Terraform 1.6.3 и новее |
| `bucket` | Не задан в коде | Передаётся при `init`: `-backend-config="bucket=..."` |

Ключи доступа к бакету в коде не указываются. Backend берёт их из переменных окружения `AWS_ACCESS_KEY_ID` и
`AWS_SECRET_ACCESS_KEY`, в пайплайне они приходят из секретов GitHub.

**Блокировка.** При `use_lockfile = true` Terraform создаёт рядом со state объект `<key>.tflock` запросом `PutObject` с
заголовком `If-None-Match: *`. Object Storage выполняет такой запрос, только если объекта ещё нет, поэтому второй
одновременный запуск получает ошибку `Error acquiring the state lock`. Отдельная база для блокировок не нужна:
блокировка через YDB (`dynamodb_table`) в Terraform 1.11 объявлена устаревшей. Нужен Terraform 1.10 или новее, это
задано в `required_version`.

**Защита state.** Бакет создаёт скрипт `bootstrap-backend.sh`:

- у каждого окружения свой бакет в своём каталоге Yandex Cloud: сервисные аккаунты `dev` не имеют доступа к state
  `prod`;
- доступ к бакету закрыт, публичного чтения нет;
- включено версионирование: испорченный или удалённый state восстанавливается из предыдущей версии;
- объекты шифруются ключом KMS окружения с ротацией раз в год, ключ защищён от удаления.

## Скрипт `scripts/bootstrap-backend.sh`

Скрипт запускается один раз на окружение администратором каталога, до первого запуска пайплайна. Нужны `yc`,
авторизованный под пользователем с ролью `admin` на каталог, и `jq`.

```bash
./scripts/bootstrap-backend.sh dev <dev-folder-id> ~/future-tf-keys
./scripts/bootstrap-backend.sh stage <stage-folder-id> ~/future-tf-keys
./scripts/bootstrap-backend.sh prod <prod-folder-id> ~/future-tf-keys
```

Аргументы: окружение (`dev`, `stage` или `prod`), ID каталога окружения, каталог для ключей. Каталог для ключей должен
быть вне репозитория.

| Шаг | Команды `yc` | Результат |
| :-: | :- | :- |
| 1 | `kms symmetric-key create` | Ключ `tfstate-<env>`: AES-256, ротация 8760 ч, защита от удаления |
| 2 | `storage bucket create`, `storage bucket update` | Бакет `future-tfstate-<env>-<folder-id>` с версионированием и шифрованием ключом из шага 1 |
| 3 | `iam service-account create` | Сервисные аккаунты `tf-plan-<env>` и `tf-apply-<env>` |
| 4 | `resource-manager folder add-access-binding`, `kms symmetric-key add-access-binding` | Роли `tf-plan-<env>`, только чтение |
| 5 | То же | Роли `tf-apply-<env>`, изменение ресурсов |
| 6 | `iam key create`, `iam access-key create` | Ключи аккаунтов в файлах `<env>-plan-*.json` и `<env>-apply-*.json` |

Скрипт работает с `set -euo pipefail` и останавливается на первой ошибке. Файлы ключей создаются с `umask 077`, то есть
доступны только владельцу. Содержимое ключей скрипт не выводит, печатает только имя бакета и список файлов.

Роли сервисных аккаунтов, все на каталог окружения, роли KMS на ключ окружения:

| Аккаунт | Роли | Почему так |
| :- | :- | :- |
| `tf-plan-<env>` | `compute.viewer`, `storage.viewer`, `kms.keys.decrypter` | `plan` читает state и текущее состояние ВМ и дисков, но ничего не может изменить. Даже если ключ этого аккаунта утечёт, инфраструктура и state не пострадают |
| `tf-apply-<env>` | `compute.editor`, `vpc.user`, `vpc.publicAdmin`, `storage.editor`, `kms.keys.encrypterDecrypter` | Создание ВМ и дисков, подключение к подсети, публичный IP (нужен для `nat = true`), запись state и удаление lock-файла |

Файлы ключей:

| Файл | Содержимое | Куда идёт |
| :- | :- | :- |
| `<env>-plan-sa-key.json`, `<env>-apply-sa-key.json` | Авторизованный ключ сервисного аккаунта для провайдера `yandex` | Секрет `YC_SA_KEY_JSON` |
| `<env>-plan-access-key.json`, `<env>-apply-access-key.json` | Статический ключ доступа к Object Storage для backend `s3` | Секреты `TF_STATE_ACCESS_KEY_ID` (`.access_key.key_id`) и `TF_STATE_SECRET_ACCESS_KEY` (`.secret`) |

После загрузки в GitHub файлы ключей нужно удалить.

## Настройка GitHub

На каждое окружение создаются две среды GitHub (Settings, Environments): `<env>-plan` для `plan` и `<env>` для `apply`.

| Среда | Правила защиты | Секреты | Переменные |
| :- | :- | :- | :- |
| `dev-plan`, `stage-plan`, `prod-plan` | Deployment branches: только `main` | Ключи аккаунта `tf-plan-<env>` | `TF_STATE_BUCKET`, `SSH_PUBLIC_KEY` |
| `dev`, `stage`, `prod` | Required reviewers: ответственные за окружение. Deployment branches: только `main`. Для `prod` дополнительно Prevent self-review | Ключи аккаунта `tf-apply-<env>` | `TF_STATE_BUCKET` |

Имена секретов в обеих средах одинаковые, значения разные:

| Имя | Тип | Значение |
| :- | :- | :- |
| `YC_SA_KEY_JSON` | Секрет | Содержимое файла `<env>-<plan или apply>-sa-key.json` |
| `TF_STATE_ACCESS_KEY_ID` | Секрет | `.access_key.key_id` из `<env>-<plan или apply>-access-key.json` |
| `TF_STATE_SECRET_ACCESS_KEY` | Секрет | `.secret` из того же файла |
| `TF_STATE_BUCKET` | Переменная | Имя бакета, которое вывел скрипт |
| `SSH_PUBLIC_KEY` | Переменная | Публичный SSH-ключ для ВМ |

Пример для `dev-plan` через `gh`, значения читаются из файлов и не попадают в историю команд:

```bash
gh secret set YC_SA_KEY_JSON --env dev-plan < ~/future-tf-keys/dev-plan-sa-key.json
jq -r .access_key.key_id ~/future-tf-keys/dev-plan-access-key.json | gh secret set TF_STATE_ACCESS_KEY_ID --env dev-plan
jq -r .secret ~/future-tf-keys/dev-plan-access-key.json | gh secret set TF_STATE_SECRET_ACCESS_KEY --env dev-plan
gh variable set TF_STATE_BUCKET --env dev-plan --body future-tfstate-dev-<dev-folder-id>
gh variable set SSH_PUBLIC_KEY --env dev-plan < ~/.ssh/id_ed25519.pub
```

Для среды `dev` те же команды с `--env dev` и файлами `dev-apply-*`, без `SSH_PUBLIC_KEY`.

В `.tfvars` окружений нужно подставить `cloud_id`, `folder_id` и `subnet_id`. Это идентификаторы, не секреты.

## Пайплайн

Файл: [`.github/workflows/terraform.yml`](../.github/workflows/terraform.yml).

### Запуск

| Событие | Что выполняется | Окружение |
| :- | :- | :- |
| `pull_request` с изменениями в `Task1Advanced/`, `Task2Advanced/` или в самом workflow | `fmt`, `validate` | Все три, без доступа к облаку |
| `push` в `main` с теми же путями | `fmt`, `validate`, `plan`, `apply` после подтверждения | `dev` |
| `workflow_dispatch` (кнопка Run workflow на вкладке Actions) | `fmt`, `validate`, `plan`, `apply` после подтверждения | Выбирается в списке: `dev`, `stage` или `prod` |

### Jobs

```mermaid
flowchart LR
    fmt[fmt] --> plan
    validate["validate: dev, stage, prod"] --> plan
    plan["plan<br/>среда env-plan"] -->|plan-файл| apply["apply<br/>среда env, подтверждение"]
```

**`fmt`.** `terraform fmt -check -recursive -diff` для `Task1Advanced` и `Task2Advanced`. Падает, если код не
отформатирован, и показывает разницу.

**`validate`.** Матрица по трём окружениям, `fail-fast: false`, чтобы ошибка в одном окружении не скрывала ошибки в
других:

1. `terraform init -backend=false`: скачивает провайдер и подключает модуль, к бакету не обращается, поэтому секреты не
   нужны и проверка работает на любом PR.
2. `terraform validate`: синтаксис, типы, ссылки между модулем и окружением.

**`plan`.** Только для `push` и `workflow_dispatch`, после успешных `fmt` и `validate`. Работает в среде
`<env>-plan` с ключами аккаунта `tf-plan-<env>`:

1. `terraform init -backend-config="bucket=${TF_STATE_BUCKET}"`: подключает удалённый state окружения.
2. `terraform plan -lock=false -var-file="<env>.tfvars" -out=tfplan`: план сохраняется в файл. `-lock=false` нужен,
   потому что у аккаунта `tf-plan-<env>` нет прав записи в бакет. План не изменяет state, а устаревший план защищён на
   шаге `apply`.
3. `terraform show -no-color tfplan` в сводку запуска: тот, кто подтверждает `apply`, видит план на странице запуска.
4. Загрузка `tfplan` и `.terraform.lock.hcl` в артефакт `tfplan-<env>`, срок хранения один день.

**`apply`.** После `plan`, в среде `<env>`. GitHub не запускает job, пока ревьюер из Required reviewers не нажмёт
Approve and deploy. Это и есть подтверждение `apply`. Ключи аккаунта `tf-apply-<env>` доступны только этому job:

1. Скачивание артефакта `tfplan-<env>`.
2. `terraform init` с тем же бакетом. Lock-файл провайдеров из артефакта гарантирует те же версии провайдеров, что при
   `plan`.
3. `terraform apply tfplan`: применяется ровно тот план, который видел ревьюер. Если state изменился после `plan`,
   Terraform отклоняет устаревший план (`Saved plan is stale`). Во время `apply` state заблокирован через
   `use_lockfile`.

### Переменные и настройки workflow

| Где | Имя | Назначение |
| :- | :- | :- |
| `env` workflow | `TF_VERSION` | Версия Terraform для всех job: `1.17.3` |
| `env` workflow | `TF_IN_AUTOMATION`, `TF_INPUT` | Вывод без подсказок для интерактивного запуска, запрет запросов ввода |
| `env` job | `TF_ENV` | Выбранное окружение: `inputs.environment`, для `push` это `dev` |
| `env` job | `YC_SERVICE_ACCOUNT_KEY_FILE` | Ключ сервисного аккаунта для провайдера `yandex`. Провайдер принимает в этой переменной содержимое JSON, файл на диск не пишется |
| `env` job | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` | Статический ключ для backend `s3` |
| `env` job | `TF_STATE_BUCKET` | Бакет state, передаётся в `-backend-config` |
| `env` job `plan` | `TF_VAR_ssh_public_key` | Значение переменной `ssh_public_key`. В `apply` не нужно: значения переменных хранятся в plan-файле |

### Безопасность и изоляция

- `permissions: contents: read`: токен `GITHUB_TOKEN` только читает репозиторий.
- `actions/checkout` с `persist-credentials: false`: токен не остаётся в `.git/config` на раннере.
- Все actions закреплены по SHA коммита, версия указана в комментарии. Тег нельзя подменить незаметно.
- Секреты хранятся только в средах GitHub, свои у каждого окружения. `validate` работает без секретов, поэтому PR из
  форка не получает доступа к облаку.
- Разделение `plan` и `apply`: `plan` выполняется аккаунтом только с чтением, изменять инфраструктуру может только job
  `apply` после подтверждения. Deployment branches ограничивает обе среды веткой `main`.
- Секреты и переменные попадают в шаги через `env`, а не подставляются в текст команд выражениями `${{ }}`. Это
  исключает инъекцию команд через их значения.
- `concurrency` по окружению: два запуска для одного окружения не выполняются одновременно, запуск, ждущий
  подтверждения, не отменяется. Для PR предыдущая проверка отменяется при новом push.
- Артефакт с планом хранится один день.
- `.gitignore` исключает `.terraform/`, файлы state и `tfplan`.

Workflow проверен `actionlint` и `zizmor` (аудит безопасности GitHub Actions): замечаний нет.

## Локальный запуск

Тот же код можно запустить вручную с ключами аккаунта `tf-apply-<env>`:

```bash
cd Task2Advanced/envs/dev
export YC_SERVICE_ACCOUNT_KEY_FILE=~/future-tf-keys/dev-apply-sa-key.json
export AWS_ACCESS_KEY_ID=$(jq -r .access_key.key_id ~/future-tf-keys/dev-apply-access-key.json)
export AWS_SECRET_ACCESS_KEY=$(jq -r .secret ~/future-tf-keys/dev-apply-access-key.json)
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519.pub)"

terraform init -backend-config="bucket=future-tfstate-dev-<dev-folder-id>"
terraform plan -var-file=dev.tfvars -out=tfplan
terraform apply tfplan
```

Если `registry.terraform.io` недоступен, перед `init` нужно настроить зеркало провайдеров, как в разделе «Запуск»
[README задания 1](../Task1Advanced/README.md).

## Проверка, что state не хранится локально

- После `init` и `apply` в каталоге окружения нет файла `terraform.tfstate`. В `.terraform/terraform.tfstate` лежат
  только настройки backend, без ресурсов.
- `terraform state list` выводит ресурсы, прочитанные из бакета.
- В бакете есть объект state:
  `yc storage s3api list-objects --bucket future-tfstate-dev-<dev-folder-id> --prefix dev/`.
- Во время `apply` в бакете виден lock-файл `dev/terraform.tfstate.tflock`, после завершения он удаляется.
