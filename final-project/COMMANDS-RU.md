# Команды: от исходников до доказательств

Копируйте только содержимое блоков, **без приглашения консоли и без вывода**. Секции 1–5 и 7–8 — Windows PowerShell; секция 6 — Bash **внутри SSH на учебной ВМ**. При ошибке остановитесь. `terraform apply` создаёт платные ресурсы; здесь это инструкция, а не отчёт о развёртывании.

## 1. Рабочая папка и вход в облако

```powershell
$root = 'D:\bot\экзамен'
Set-Location $root
terraform version
yc version
docker version
git --version
yc config get folder-id
yc config get cloud-id
```

Используйте выделенный учебный каталог. При отсутствии профиля сначала настройте его через `yc init`. Docker Desktop/движок нужен в режиме Linux containers, а не только установленный `docker.exe`. Для этого проекта ориентир — Terraform 1.17.1. Локальная учётная запись развёртывания должна иметь права на создание указанных ресурсов/назначение одобренных ролей и push в реестр; ВМ получает только `container-registry.images.puller` на учебный реестр.

```powershell
function Read-Hidden([string]$prompt) {
  $s = Read-Host $prompt -AsSecureString
  [Net.NetworkCredential]::new('', $s).Password
}
$env:YC_TOKEN = (yc iam create-token)
if ($LASTEXITCODE -ne 0 -or !$env:YC_TOKEN) { throw 'Не удалось получить IAM-токен' }
$env:TF_VAR_folder_id = (yc config get folder-id)
$env:TF_VAR_cloud_id = (yc config get cloud-id)
$env:TF_VAR_db_password = Read-Hidden 'Пароль пользователя MySQL (сохраните в менеджере паролей)'
```

Для приведённого ниже безопасного ввода dotenv выберите длинный уникальный пароль из латинских букв верхнего/нижнего регистров, цифр и символов `_-!` (например, сгенерируйте не менее 16 символов (рекомендуется 20 и более)). Не используйте пример из интернета. Не вводите секрет прямо в команду; не включайте трассировку/запись экрана при вводе.

## 2. Backend и переменные

```powershell
Set-Location "$root\infra"
if (!(Test-Path backend.hcl)) { Copy-Item backend.hcl.example backend.hcl }
if (!(Test-Path terraform.tfvars)) { Copy-Item terraform.tfvars.example terraform.tfvars }
notepad backend.hcl
notepad terraform.tfvars
```

**ВАЖНО ПЕРЕД INIT:** посмотри имя существующего приватного бакета командой `yc storage bucket list` и подставь его в `bucket` в backend.hcl. Не используй заглушку. Удали строки `cloud_id` и `folder_id` с заглушками из terraform.tfvars, если передал их через TF_VAR; у tfvars выше приоритет. Укажи свой действующий внешний IPv4 с /32 в `ssh_source_cidr`.

В `backend.hcl` укажите существующий **закрытый** S3-бакет и **новый уникальный ключ**, например `exam-netology/alex-01/terraform.tfstate` (не ключ из ДЗ). Бакет создаётся отдельно от экзаменационного стека. Включите версионирование средствами Object Storage. Endpoint Yandex и `use_lockfile = true` уже заданы в `infra/versions.tf`; не дублируйте их в backend.hcl. Дайте используемому S3-аккаунту чтение/запись state, доступ к списку по префиксу и чтение/запись/удаление `.tflock`, а не публичный доступ. Не записывайте access key в backend-файл: даже `-backend-config` сохраняется локально в метаданных Terraform.

В `terraform.tfvars` задайте `ssh_public_key_path` как путь к **публичному** ключу, например `C:/Users/ВАШ_ЛОГИН/.ssh/id_ed25519.pub`; приватный ключ остаётся на ПК. Значения `folder_id` и `cloud_id`, если они заполнены в tfvars, имеют приоритет над окружением: уберите демонстрационные строки либо замените реальными. Проверьте остальные обязательные поля по шаблону, особенно разрешённый адрес SSH администратора (`/32`), зону и размеры платных ресурсов. Изменяемый `image_tag` должен совпасть с полученным далее `image_uri`. Пароль БД задаётся **только** через TF_VAR_db_password; переменная sensitive и ephemeral, ресурс использует password_wo. Значение не попадает в plan/state через этот аргумент; сами файлы остаются конфиденциальными. Для опционального Lockbox см. [инструкцию](infra/optional-lockbox/README.md): CLI получает выбранную версию в переменные текущей сессии, Terraform сверяет её метаданные; payload не выводится.

```powershell
$env:AWS_ACCESS_KEY_ID = Read-Hidden 'S3 static access key ID'
$env:AWS_SECRET_ACCESS_KEY = Read-Hidden 'S3 static secret access key'
terraform fmt -check -recursive
terraform init "-backend-config=backend.hcl"
terraform validate
terraform plan "-out=exam.tfplan"
```

**📸 СКРИНШОТ 01 — `evidence/01-plan.png`:** успешный `terraform validate` и итоговая строка `terraform plan` (Plan: … to add, … to change, … to destroy). Не показывай пароль или значения секретных переменных.

Если официальный registry Terraform недоступен, из каталога infra выполните `$env:TF_CLI_CONFIG_FILE = (Resolve-Path terraformrc.example).Path`: подготовленный файл указывает официальный Yandex network mirror. Повторите init. Не отключайте проверку TLS/контрольных сумм. Если токен устарел — заново выполните присваивание `YC_TOKEN`.

## 3. Сверить план, затем применить **лично**

Проверьте, что нет удалений/замен чужих объектов, лишнего публичного доступа к MySQL и неожиданных ресурсов. Отдельно оцените стоимость managed MySQL, ВМ, дисков, публичного IP и Object Storage. **Следующая команда выполняет именно просмотренный план без повторного вопроса**. Не запускайте, пока не согласны с составом и расходами.

```powershell
# Если это новая PowerShell: повторите шаг 1 (включая функцию Read-Hidden), настройку backend-окружения и вход в infra.
if (-not $env:TF_VAR_db_password) { $env:TF_VAR_db_password = Read-Hidden 'Тот же пароль MySQL, что при plan' }
terraform apply exam.tfplan
```

**📸 СКРИНШОТ 02 — `evidence/02-vpc-sg.png`:** после успешного apply в консоли Yandex Cloud открой VPC, подсеть и правила групп безопасности (22, 80, 443; MySQL 3306 только из группы ВМ). При необходимости сделай несколько кадров.

**📸 СКРИНШОТ 03А — `evidence/03-vm.png`:** карточка запущенной ВМ, публичный IP, привязанная группа безопасности и сервисный аккаунт. Не раскрывай содержимое user-data.

**📸 СКРИНШОТ 04 — `evidence/04-mysql.png`:** кластер MySQL в рабочем состоянии, база и пользователь, отсутствие публичного IP у БД. Не открывай пароль.

При изменении параметров нужен новый plan. Файл `exam.tfplan` не публиковать. По завершении:

```powershell
$vm = terraform output -raw vm_public_ip
$sshUser = terraform output -raw ssh_user
$image = terraform output -raw image_uri
$dbHost = terraform output -raw db_host
$dbUser = terraform output -raw db_user
$dbName = terraform output -raw db_name
$target = "$sshUser@$vm"
$sshKey = Read-Host 'Полный путь к приватному SSH-ключу, соответствующему ssh_public_key_path'
if (!(Test-Path -LiteralPath $sshKey -PathType Leaf)) { throw 'Приватный ключ не найден' }
```

## 4. Собрать и загрузить образ с Windows

```powershell
Set-Location $root
cmd /d /c "yc iam create-token | docker login --username iam --password-stdin cr.yandex"
if ($LASTEXITCODE -ne 0) { throw 'Registry login не выполнен' }
docker build --platform linux/amd64 -t $image ./app
if ($LASTEXITCODE -ne 0) { throw 'Сборка не завершена' }
docker push $image
if ($LASTEXITCODE -ne 0) { throw 'Образ не опубликован' }
docker logout cr.yandex
```

**📸 СКРИНШОТ 05 — `evidence/05-registry.png`:** успешный `docker push` (digest), затем Yandex Container Registry с репозиторием, тегом и digest образа. Отдельно покажи две стадии `FROM` в `app/Dockerfile` (`evidence/05-multistage.png`). Не показывай токен или Docker config.

Сохраните digest из push. Не показывайте `~/.docker/config.json`. Чтобы push прошёл, пользователю сборки нужна роль `container-registry.images.pusher` или эквивалентные права на этот реестр.

## 5. Передать только публичные настройки и файлы Compose на ВМ

Сверьте отпечаток SSH-хоста с доверенным источником (например, через консоль ВМ); не отключайте проверку ключа.

```powershell
ssh -i $sshKey $target 'mkdir -p ~/exam && chmod 700 ~/exam'
if ($LASTEXITCODE -ne 0) { throw 'SSH не готов' }
$pub = @("APP_IMAGE=$image","DB_HOST=$dbHost","DB_PORT=3306","DB_NAME=$dbName","DB_USER=$dbUser","DB_SSL_CA=/run/yc-certs/root.crt")
[IO.File]::WriteAllLines((Join-Path $root 'runtime-public.env'),$pub,[Text.UTF8Encoding]::new($false))
$deploy = @('docker-compose.yml','nginx.conf','runtime-public.env')
scp -i $sshKey @deploy "${target}:exam/"
if ($LASTEXITCODE -ne 0) { throw 'Файлы не доставлены' }
ssh -i $sshKey $target
```

## 6. Внутри SSH, Bash: запуск и проверка

```bash
cd ~/exam
cloud-init status --wait
sudo docker version --format '{{.Server.Version}}'
sudo docker compose version
mkdir -p certs
curl --fail --silent --show-error --location https://storage.yandexcloud.net/cloud-certs/RootCA.pem -o certs/root.crt
openssl x509 -in certs/root.crt -noout -subject
```

**📸 СКРИНШОТ 03Б — `evidence/03-cloud-init.png`:** в SSH-терминале видны `cloud-init status: done`, версии Docker и Docker Compose. Не показывай содержимое облачных метаданных или секреты.

Далее пароль не попадает в историю shell. Он должен совпадать с TF_VAR_db_password. При вводе символы не видны.

```bash
(
  set -eu
  umask 077
  IFS= read -rs -p 'Пароль БД: ' pw; printf '\n'
  [[ "$pw" =~ ^[A-Za-z0-9_!-]{16,}$ ]] || { echo 'См. требования к паролю в шаге 1; файл не изменён' >&2; exit 1; }
  tmp=$(mktemp .env.XXXXXX)
  trap 'rm -f -- "$tmp"' EXIT
  tr -d '\r' <runtime-public.env >"$tmp"
  printf 'DB_PASSWORD=%s\n' "$pw" >>"$tmp"
  unset pw
  mv -- "$tmp" .env
  chmod 600 .env
)
```

Если ввод не удался, остановитесь. Для VM pull берёт **краткоживущий IAM-токен назначенной учётной записи ВМ**, не static S3 key/SSH-ключ. Не запускайте curl к metadata отдельно: результат содержит токен.

```bash
(
  set -euo pipefail
  curl -fsS -H 'Metadata-Flavor: Google' 'http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/token' |
    python3 -c 'import json,sys; print(json.load(sys.stdin)["access_token"])' |
    sudo docker login cr.yandex -u iam --password-stdin
  trap 'sudo docker logout cr.yandex >/dev/null' EXIT
  sudo docker compose config --quiet
  sudo docker compose pull
  sudo docker compose up -d
  sudo docker compose ps
)
curl -fsS http://127.0.0.1/health
```

**📸 СКРИНШОТ 06 — `evidence/06-compose.png`:** успешный `docker compose ps`: приложение и nginx запущены; ниже виден успешный `/health`. Не снимай полный `docker compose config` или содержимое `.env`.

При запуске контейнеров в статусе starting подождите и повторите `docker compose ps` и `curl`; если БД недоступна, проверьте DNS, SG TCP/3306, состояние БД и CA, не открывая MySQL в интернет. Пароль не выводить, `docker compose config` без `--quiet` не запускать на запись. ВМ использует FQDN Managed MySQL и CA; сертификат сервера нельзя проверять по случайному IP. Выйдите из SSH: `exit`.

## 7. Проверить с Windows и оформить сдачу

```powershell
curl.exe -fsS "http://$vm/health"
curl.exe -fsS "http://$vm/"
curl.exe -fsS "http://$vm/"
curl.exe -fsS "http://$vm/requests"
```

**📸 СКРИНШОТ 07 — `evidence/07-app.png`:** приложение открыто в браузере по публичному IP ВМ. Покажи также `/health` и `/requests`, где после двух обращений к `/` видны две разные записи (`evidence/07-requests.png`).

Откройте веб-сайт в браузере, сравните ID/время двух запросов. Для демонстрации lock (опционально): после init откройте в первой PowerShell `terraform -chdir=infra console` из корня проекта, **оставьте открытой**. В другой PowerShell с теми же S3-данными и переменными выполните `terraform -chdir=infra plan -lock-timeout=0s`. Ожидается конфликт только если backend действительно удерживает lock. Зафиксируйте фактический вывод или объект `.tflock`; завершите консоль через `exit` и перепроверьте plan. Не используйте force-unlock, -lock=false или завершение процесса. Не фото­графируйте состояние через state pull.

**📸 СКРИНШОТ 08 — `evidence/08-state.png` и `evidence/08-lock.png`:** в Object Storage виден объект удалённого state, без открытия его содержимого; для доказательства блокировки сними конфликт второго `plan` (Error acquiring the state lock) до выхода из первой консоли, затем успешный повтор после освобождения lock. Ошибка авторизации вместо конфликта не считается. Скрывай секреты; не открывай содержимое state.

Только в отдельном репозитории сдачи и после проверки преподавательских требований к ветке/PR:

```powershell
Set-Location $root
git status --short --branch
git check-ignore -- infra/backend.hcl infra/terraform.tfvars infra/exam.tfplan .env
git diff
```

Если это ещё не Git-репозиторий, сначала создайте отдельный репозиторий и настройте его remote; не используйте старый репозиторий ДЗ автоматически. Пример для новой согласованной ветки (если она уже есть, переключитесь на неё без `-c`):

```powershell
git switch -c exam-yandex-cloud
git add -- README.md COMMANDS-RU.md SCREENSHOTS-RU.md .gitignore .env.example infra app lock-proof docker-compose.yml nginx.conf
if (Test-Path evidence) { git add -- evidence }
git diff --cached --stat
git diff --cached
```

Проверьте содержимое и сами снимки, проигнорированные секреты не добавляйте через `-f`. Другие нужные **проверенные** примеры/исходники добавьте поимённо. Только затем:

```powershell
git commit -m "Итоговая работа: приложение в Yandex Cloud"
git push -u origin HEAD
```

**📸 СКРИНШОТ 09 — `evidence/09-git.png`:** в GitHub открыта ветка итоговой работы, README, исходники Terraform, Dockerfile, Compose и ссылки на фактические скриншоты. Не публикуй state, plan, `.env`, ключи и пароли.

Отправляйте ссылку на **нужную ветку** и реальные результаты. Не заявляйте выполненными шаги, которые не запускались.

## 8. После оценки — остановить расходы

До проверки уточните, должен ли стенд оставаться живым. После неё:

```powershell
Set-Location "$root\infra"
terraform plan -destroy
```

Убедитесь, что все цели только экзаменационные. Если облако не разрешает удалить непустой реестр, удаляйте только подтверждённые учебные образы этого реестра, затем повторите план. Учтите защиту БД от удаления и желаемые резервные копии; не выключайте защиту чужих ресурсов. **Только когда согласны удалить свой стенд**, выполните `terraform destroy` и лично подтвердите. Старый S3-бакет из ДЗ не удалять. Проверьте консоль ресурсов/биллинга: выключенная ВМ не означает отсутствие расходов за диск, IP и базы. По окончании сессии:

```powershell
Remove-Item Env:TF_VAR_db_password,Env:YC_TOKEN,Env:AWS_SECRET_ACCESS_KEY,Env:AWS_ACCESS_KEY_ID -ErrorAction SilentlyContinue
```

**Первичные источники:** [state в Object Storage](https://yandex.cloud/ru/docs/tutorials/infrastructure-management/terraform-state-storage), [S3 use_lockfile](https://developer.hashicorp.com/terraform/language/backend/s3#state-locking), [Container Registry: аутентификация](https://yandex.cloud/ru/docs/container-registry/operations/authentication), [учётная запись ВМ](https://yandex.cloud/ru/docs/compute/operations/vm-connect/auth-inside-vm), [MySQL и доверенный CA](https://yandex.cloud/ru/docs/managed-mysql/operations/connect/).

