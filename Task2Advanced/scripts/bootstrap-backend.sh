#!/usr/bin/env bash
# Готовит удалённый backend Terraform и сервисные аккаунты CI для одного окружения.
# Запуск: ./bootstrap-backend.sh <dev|stage|prod> <folder-id> <каталог для ключей вне репозитория>
# Нужны yc (авторизован под пользователем с ролью admin на каталог) и jq.
set -euo pipefail

env_name="${1:?укажите окружение: dev, stage или prod}"
folder_id="${2:?укажите ID каталога окружения}"
keys_dir="${3:?укажите каталог для ключей вне репозитория}"

case "${env_name}" in
  dev | stage | prod) ;;
  *)
    echo "неизвестное окружение: ${env_name}" >&2
    exit 1
    ;;
esac

bucket="future-tfstate-${env_name}-${folder_id}"
plan_sa="tf-plan-${env_name}"
apply_sa="tf-apply-${env_name}"

# Ключи создаются с правами только для владельца.
umask 077
mkdir -p "${keys_dir}"

grant_folder_role() {
  yc resource-manager folder add-access-binding "${folder_id}" \
    --role "$1" --service-account-id "$2" >/dev/null
}

grant_key_role() {
  yc kms symmetric-key add-access-binding "${kms_key_id}" \
    --role "$1" --service-account-id "$2" >/dev/null
}

create_keys() {
  local sa_id="$1" prefix="$2"
  yc iam key create --service-account-id "${sa_id}" \
    --output "${keys_dir}/${prefix}-sa-key.json" >/dev/null
  yc iam access-key create --service-account-id "${sa_id}" \
    --format json >"${keys_dir}/${prefix}-access-key.json"
}

echo "1. Ключ KMS tfstate-${env_name}"
kms_key_id=$(yc kms symmetric-key create --folder-id "${folder_id}" \
  --name "tfstate-${env_name}" --default-algorithm aes-256 \
  --rotation-period 8760h --deletion-protection --format json | jq -r .id)

echo "2. Бакет ${bucket}: закрытый доступ, версионирование, шифрование ключом KMS"
yc storage bucket create --folder-id "${folder_id}" --name "${bucket}" >/dev/null
yc storage bucket update --name "${bucket}" \
  --versioning versioning-enabled --encryption "key-id=${kms_key_id}" >/dev/null

echo "3. Сервисные аккаунты ${plan_sa} и ${apply_sa}"
plan_sa_id=$(yc iam service-account create --folder-id "${folder_id}" \
  --name "${plan_sa}" --format json | jq -r .id)
apply_sa_id=$(yc iam service-account create --folder-id "${folder_id}" \
  --name "${apply_sa}" --format json | jq -r .id)

echo "4. Роли ${plan_sa}: только чтение ресурсов и state"
grant_folder_role compute.viewer "${plan_sa_id}"
grant_folder_role storage.viewer "${plan_sa_id}"
grant_key_role kms.keys.decrypter "${plan_sa_id}"

echo "5. Роли ${apply_sa}: управление ВМ и запись state"
grant_folder_role compute.editor "${apply_sa_id}"
grant_folder_role vpc.user "${apply_sa_id}"
grant_folder_role vpc.publicAdmin "${apply_sa_id}"
grant_folder_role storage.editor "${apply_sa_id}"
grant_key_role kms.keys.encrypterDecrypter "${apply_sa_id}"

echo "6. Ключи сервисных аккаунтов в ${keys_dir}"
create_keys "${plan_sa_id}" "${env_name}-plan"
create_keys "${apply_sa_id}" "${env_name}-apply"

echo
echo "Бакет state: ${bucket}"
echo "Файлы ключей (содержимое не выводится):"
ls -1 "${keys_dir}"/"${env_name}"-*.json
