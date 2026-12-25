# Экзамен: инфраструктура в Yandex Cloud

Два сегмента одной VPC и зоны: публичная Ubuntu 24.04 для приложения и один приватный Managed MySQL 8.0. Отказоустойчивости между зонами нет. VM: 2 vCPU/20%, 2 ГБ, HDD 20 ГБ, динамический публичный IP. MDB: s2.micro, SSD 16 ГБ. На VM открыты 80/443 для клиентов и 22 только с одного адреса оператора /32. 3306 доступен только из группы приложения. Правило 443 **не выпускает сертификат** и само TLS не включает. Единственное разрешение сервисного аккаунта VM — чтение образов из **своего нового реестра**; binding управляет puller только там. Публикация образа требует отдельных прав у оператора. Сам Docker не заменяет авторизацию в registry.

## Подготовка оператора

1. Установите Terraform **1.17.1**, YC CLI, Docker для сборки/публикации и SSH-клиент. Укажите существующий открытый SSH-ключ в формате OpenSSH; приватный ключ Terraform не читает. Задайте реальный внешний IPv4 подключения (сменился VPN/IP — обновите CIDR).
2. Нужен **существующий частный** bucket Yandex Object Storage с отключённым публичным доступом; лучше включить versioning и шифрование. Создание bucket — отдельный bootstrap, этот модуль его не создаёт и не удаляет. Можно переиспользовать учебный bucket с новым **уникальным** ключом, никогда не указывайте путь другого ДЗ. Выделите для state отдельные S3-учётные данные: листинг ограниченного префикса, чтение/запись объекта state, чтение/запись/удаление парного объекта `.tflock`. Не отключайте locking и не снимайте чужой активный lock.
3. Скопируйте примеры в `terraform.tfvars` и `backend.hcl`; исправьте заполнители. Пароль не пишите в файлы. Оператору нужны права создавать VPC/SG, VM, MDB, реестр, сервисный аккаунт и назначить ему puller на реестр/привязать SA к VM. Авторизация провайдера отдельна от S3: задайте `YC_TOKEN` через IAM token доверенного профиля yc; S3 — `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` из защищённого источника в текущую сессию. Не добавляйте их в backend.hcl, tfvars, cloud-init, CLI-аргументы, Git или скриншоты.
4. В PowerShell **из infra** (только локальная подготовка, облако не создано):
```powershell
if (!(Test-Path terraform.tfvars)) { Copy-Item terraform.tfvars.example terraform.tfvars }
if (!(Test-Path backend.hcl)) { Copy-Item backend.hcl.example backend.hcl }
$env:TF_CLI_CONFIG_FILE=(Resolve-Path terraformrc.example).Path
$env:YC_TOKEN=yc iam create-token
if ($LASTEXITCODE -ne 0 -or !$env:YC_TOKEN) { throw "Нет IAM токена" }
$env:TF_VAR_db_password=[Net.NetworkCredential]::new('',(Read-Host 'Пароль MySQL (20+ символов, см. COMMANDS-RU.md)' -AsSecureString)).Password
terraform fmt -check
terraform init -backend=false
terraform validate
```
Перед следующим шагом отредактируйте скопированные файлы и задайте S3-учётные данные. Первая пара команд создаёт локальные файлы только при их отсутствии. Для Linux экспортируйте аналогичные переменные; путь TF_CLI_CONFIG_FILE должен быть абсолютным.

## Позже, когда оператор решит разворачивать

```powershell
terraform init -reconfigure -backend-config=backend.hcl
terraform plan -out=exam.tfplan
# Изучите план и цену. Только затем, при отдельном решении:
terraform apply exam.tfplan
$hostIP = terraform output -raw vm_public_ip
$login = terraform output -raw ssh_user
ssh "$login@$hostIP" "cloud-init status --wait && docker compose version"
```
При нестандартном ключе добавьте `ssh -i <локальный-приватный-ключ>`. SSH соединяйте с проверкой host key; заново войдите после cloud-init, если первая сессия открылась до назначения группы docker. Пользователь docker имеет административный доступ на VM. Связь 3306 проверяйте **с VM**, не открывая её для ПК. Для проекта передайте из локальных outputs: `vm_public_ip`, `registry_id`, `db_host` (внутренний FQDN), `db_name`, `db_user`, `ssh_user`, `image_uri` (`cr.yandex/<registry_id>/exam-app:<image_tag>`). Приложение получает DB_HOST/DB_PORT=3306/DB_USER/DB_PASSWORD/DB_NAME; пароль берётся из той же защищённой переменной, **не** из output. Проверка cloud-init не заменяет внешний smoke-test приложения. Переменная пароля ephemeral, поле провайдера write-only; для сохранённого плана передайте пароль также при apply. Ротация: увеличьте db_password_version и одновременно обновите секрет приложения. По окончании удалите переменную из сессии.

После сдачи оцените стоимость: Managed MySQL продолжает тарифицироваться независимо от остановки VM. Для осознанного удаления сначала разберите план `terraform plan -destroy`; реестр может потребовать отдельного удаления **своих** образов. Bucket со state и чужие ресурсы не удаляйте.

Опция [Lockbox](optional-lockbox/README.md). [Провайдер v0.250.0 и схемы](https://github.com/yandex-cloud/terraform-provider-yandex/tree/v0.250.0/docs/resources) · [S3 state/locks](https://developer.hashicorp.com/terraform/language/backend/s3) · [Docker apt Ubuntu](https://docs.docker.com/engine/install/ubuntu/) · [YC: Lockbox payload](https://yandex.cloud/en/docs/cli/cli-ref/lockbox/cli-ref/payload/get).
