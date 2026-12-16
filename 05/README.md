# Домашнее задание 05: использование Terraform в команде

[Условие задания](https://github.com/netology-code/ter-homeworks/blob/main/05/hw-05.md) · [Код Terraform](../04/src) · [Валидация IP](validation) · [Изолированный тест блокировки](lock-demo)

Рабочая ветка: `terraform-05`, создана из `terraform-04`. В проекте сохранено исходное ограничение `~> 1.17.0`; в задании указано `~> 1.12.0`. Ниже отмечено, какие пункты требуют фактических результатов. Миграция, блокировка и разблокировка проверены в изолированном тесте. Сканирование и PR ещё не завершены.

## Задание 0. Статья

[«Не привет»](https://neprivet.com/): в первом сообщении сразу полезно дать контекст и сформулировать вопрос, чтобы собеседнику не приходилось вытягивать его вторым сообщением.

## Задание 1. TFLint и Checkov

Проверяются оригинальные каталоги курса, а не исправленная ветка ДЗ 4. `terraform init` здесь не нужен.

```powershell
git clone --depth 1 https://github.com/netology-code/ter-homeworks.git ter-hw05-upstream

foreach ($exercise in '04/src', '04/demonstration1') {
    Push-Location (Join-Path '.\ter-hw05-upstream' $exercise)
    Write-Host "=== $exercise ==="
    tflint --recursive
    checkov -d . --framework terraform --download-external-modules false --skip-download --compact
    Pop-Location
}
```

Проверил исходники курса на [ревизии `90068eb`](https://github.com/netology-code/ter-homeworks/tree/90068eba4d48435608fca604f1614f5a991189c3), без `terraform init`, TFLint 0.58.1 и Checkov 3.4.14. В таблице каждый тип замечания указан один раз.

| Инструмент | Правило | Что обнаружено |
| --- | --- | --- |
| TFLint | `terraform_required_providers` | Нет ограничений версий провайдеров: Yandex в обоих каталогах, а в демонстрации также `random` и `template`. |
| TFLint | `terraform_unused_declarations` | Объявлены переменные, которые конфигурация не использует. |
| TFLint | `terraform_module_pinned_source` | В демонстрации оба вызова берут внешний модуль по изменяемой ветке `ref=main`. |
| Checkov | `CKV_TF_1` | Оба вызова модуля в демонстрации не закреплены на хеше коммита. |
| Checkov | `CKV_TF_2` | Эти же вызовы не закреплены и на теге с номером версии. |

TFLint: 4 предупреждения в `04/src`, 6 в `04/demonstration1`. Checkov: в `04/src` завершился с кодом 0 без отчёта о проверенных ресурсах; это не подтверждает покрытие внешних модулей. В демонстрации — 4 срабатывания по двум правилам. Checkov запущен без обращения за внешними модулями и метаданными Prisma Cloud.

## Задание 2. Миграция и блокировка состояния

### 1. Подготовка — скрины команд не нужны

Из корня **существующей локальной копии** ДЗ 4, где лежит её state, не из чистого клона:

```powershell
git status --short
git fetch origin
git switch --track origin/terraform-05  # если локальной ветки ещё нет
# Если локальная ветка уже есть: git switch terraform-05; git pull --ff-only
Set-Location .\04\src
terraform version

Copy-Item .\backend.hcl.example .\backend.hcl
notepad .\backend.hcl    # замените только имя бакета
```

Создайте отдельный **приватный** бакет Object Storage, включите версионирование. Создайте учебный сервисный аккаунт и ограничьте доступ бакетом или отдельным учебным каталогом. Для state нужны чтение и запись; для lock-файла также удаление. `storage.editor` на отдельном учебном каталоге подходит, если ему виден этот бакет. Для S3 используйте статическую пару ключей сервисного аккаунта. Terraform-провайдер Yandex для проверки инфраструктуры авторизуется отдельно: AWS-переменные подключают только S3-бэкенд.

```powershell
Remove-Item Env:AWS_SESSION_TOKEN -ErrorAction SilentlyContinue
$env:AWS_ACCESS_KEY_ID = Read-Host 'Access key ID учебного аккаунта'
$env:AWS_SECRET_ACCESS_KEY = [Net.NetworkCredential]::new('', (Read-Host 'Secret access key' -AsSecureString)).Password

if (Test-Path .\terraform.tfstate) {
    $backup = Join-Path $env:TEMP "tf05-$([guid]::NewGuid()).tfstate"
    Copy-Item -LiteralPath .\terraform.tfstate -Destination $backup -ErrorAction Stop
}
```

Не открывайте для записи одновременно один state в двух рабочих копиях. Не публикуйте `backend.hcl`, `*.tfstate`, сохранённые планы, токены и ключи. Выход `terraform state pull` на скрин не нужен. Если локального state нет, `init` подключит backend, но это не докажет миграцию. ДЗ 4 завершалось удалением ресурсов: прежде чем мигрировать, убедитесь, что перед вами именно нужный учебный state, даже если его список ресурсов пуст.

### 2. Скриншоты, которые нужны

1. **`01-bucket.png`** — приватный бакет, включённое версионирование. **`02-access.png`** — роль сервисного аккаунта без Access Key, Secret Key или токена.
2. **`03-migrate.png`** — выполните `terraform init -migrate-state -backend-config=backend.hcl`. Если Terraform просит разрешить копирование, подтвердите только перенос своего учебного состояния. Снимите результат миграции. Можно дополнительно снять объект `terraform.tfstate` в бакете, без открытия его содержимого.
3. **`04-lock-error.png`** — окно A: `terraform console` и оставить на приглашении `>`. Окно B: тот же каталог и backend, `terraform apply -lock-timeout=0s`. На скрине нужны команда, `Error acquiring the state lock` и ID. Если вместо ошибки выводится предложение применить план, **не подтверждайте**.
4. **`05-force-unlock.png`** — выполните `terraform force-unlock <ID>` только для своей оставшейся блокировки, после остановки процесса, который ею владел. Снимите команду и успешный вывод. Обычный выход `exit` сам снимает блокировку; для упражнения с оставшейся блокировкой используйте отдельный учебный state по инструкции ниже.

[Документация Yandex Object Storage](https://yandex.cloud/ru/docs/terraform/tutorials/terraform-state-storage) · [S3 backend и права на lock-файл (HashiCorp)](https://developer.hashicorp.com/terraform/language/backend/s3) · [Правила force-unlock](https://developer.hashicorp.com/terraform/language/state/locking).

Примечание: штатный S3 lock-файл Terraform заканчивается на `.tflock`, а не на `.lock.info`. Для этого режима отдельная БД не нужна.

### Изолированный тест, если нужен действительно оставшийся lock

Этот каталог использует **другой S3-ключ** и один `terraform_data`; он не создаёт ВМ, сети или другие Yandex-ресурсы. В обоих окнах должны быть S3-переменные из подготовки. Из корня репозитория:

```powershell
Set-Location .\05\lock-demo
terraform init
terraform apply   # сначала проверьте, что план содержит только terraform_data.proof
Copy-Item .\s3.tf.example .\s3.tf
$bucket = Read-Host 'Имя того же учебного бакета'
terraform init -migrate-state "-backend-config=bucket=$bucket"
```

Для намеренно оставленного тестового lock: в окне A перед запуском `terraform console` выведите `$PID` оболочки. В окне B сначала воспроизведите ошибку блокировки и запишите ID из `Lock Info`. Затем остановите **только** свой тестовый процесс по указанному родителю:

```powershell
$shellA = [int](Read-Host 'PID PowerShell окна A')
$consoleA = @(Get-CimInstance Win32_Process -Filter "Name = 'terraform.exe' AND ParentProcessId = $shellA" |
    Where-Object { $_.CommandLine -match '\bconsole\b' })
if ($consoleA.Count -ne 1) { throw 'Не удалось однозначно определить свой тестовый terraform console' }
$consoleA | Select-Object ProcessId, CommandLine
# Сначала убедитесь, что это ваша console из 05/lock-demo.
Stop-Process -Id $consoleA[0].ProcessId -Force
$lockId = Read-Host 'ID из ошибки собственного lock-demo'
terraform force-unlock $lockId
```

Не переносите этот приём на общий или рабочий state.

## Результат задания 2

Создал приватный бакет Object Storage с версионированием. Сервисному аккаунту назначил роль `storage.editor` непосредственно на бакет.

В свежей локальной копии нет state от ДЗ 4, поэтому для проверки использовал отдельный каталог [`05/lock-demo`](lock-demo) с одной записью `terraform_data.proof`. Конфигурация S3 для основного проекта сохранена в [`04/src/providers.tf`](../04/src/providers.tf). ВМ, подсети и другую облачную инфраструктуру в этом прогоне не создавал.

- **Миграция:** `terraform init -migrate-state` обнаружила существующий локальный state. После подтверждения `yes` Terraform перенёс его в S3 и завершил инициализацию.
- **Блокировка:** попытка из `terraform console` в этом прогоне не дала ошибки при втором запуске. Для воспроизводимой проверки первое окно удерживало блокировку на запросе подтверждения команды `terraform apply -replace=terraform_data.proof`. В этом окне план не подтверждал. Повторный запуск в другом окне получил `412 PreconditionFailed` и `Lock Info`.
- **Разблокировка:** остановил именно этот тестовый процесс, затем снял оставшуюся блокировку по новому ID из `Lock Info`. Terraform подтвердил успех.

```text
# Миграция: подтверждение переноса существующего локального state
Do you want to copy existing state to the new backend?
Enter a value: yes
Successfully configured the backend "s3"!
Terraform has been successfully initialized!

# Второе окно: пока первое ждёт подтверждения
terraform apply -lock-timeout=0s
Error: Error acquiring the state lock
StatusCode: 412, api error PreconditionFailed
Operation: OperationTypeApply
Version: 1.17.1

# После остановки процесса, который владел тестовой блокировкой
terraform force-unlock <ID из Lock Info>
Enter a value: yes
Terraform state has been successfully unlocked!
```

Приведена сокращённая выдержка из реального вывода. Миграция подтверждена для изолированного примера; старый state ДЗ 4 не переносился. Ключей доступа на скриншотах нет.

### Скриншоты задания 2

**Бакет.** Созданный бакет доступен только с авторизацией. На втором кадре показано включённое версионирование в форме создания.

![Созданный приватный бакет](screenshots/01-bucket.png)

![Версионирование включено перед созданием](screenshots/01-bucket-versioning.png)

**Права.** Сервисный аккаунт получил роль `storage.editor` непосредственно на бакет.

![Роль сервисного аккаунта на бакете](screenshots/02-access.png)

**Миграция.** Terraform нашёл существующий локальный state, получил подтверждение и перенёс его в S3.

![Перенос локального state в S3](screenshots/03-migrate.png)

**Конкурирующий запуск.** Пока первое окно ждало подтверждения, второе получило `412 PreconditionFailed`.

![Второй Terraform не смог захватить lock](screenshots/04-lock-error.png)

**Разблокировка.** Сначала остановлен именно тестовый процесс, затем снята его оставшаяся блокировка. ID совпадает с предыдущим кадром.

![Terraform подтвердил force-unlock](screenshots/05-force-unlock.png)

## Задание 3. Hotfix и PR

Код меняется только в `terraform-hotfix`, PR направляется **в `terraform-05`**, не в `main`. PR не вливается. После прогона ищем реальные замечания, исправляем их, повторяем сканы и прикладываем выводы и сводку плана. Не используем сохранённый план или неотредактированные секреты в публичных комментариях.

```powershell
# Из 04/src с настроенным учебным backend:
tflint --recursive
checkov -d . --framework terraform --download-external-modules false --skip-download --compact
terraform validate -no-color
terraform plan -no-color
```

**Результаты, исправления, облачный план и ссылка на PR ещё не приложены.**

## Задание 4. Валидация IPv4

[Переменные и правила](validation/main.tf). `cidrhost` проверяет синтаксис, `cidrnetmask` ограничивает проверку IPv4, `alltrue` требует валидности каждого элемента списка.

**Подготовка, без скрина** (из корня репозитория):

```powershell
Set-Location .\05\validation
terraform init -backend=false -no-color
```

**Скрины:** первая пара команд показывает два корректных значения. Затем каждый плохой `default` временно подставляется отдельно, сохраняя исходные правила валидации. После каждого отрицательного прогона удаляется только тестовый override. Снимите результаты: `06-ip-valid.png`, `07-ip-invalid.png`, `08-list-invalid.png`.

```powershell
'var.ip'  | terraform console -no-color
'var.ips' | terraform console -no-color

if (Test-Path .\bad_override.tf) { throw 'Уже существует bad_override.tf, разберитесь перед тестом' }
Copy-Item .\bad-ip.tf.example .\bad_override.tf
try { 'var.ip' | terraform console -no-color } finally { Remove-Item .\bad_override.tf }

Copy-Item .\bad-list.tf.example .\bad_override.tf
try { 'var.ips' | terraform console -no-color } finally { Remove-Item .\bad_override.tf }
```

Ошибка в двух отрицательных тестах ожидаема. Проверка выполнена на Terraform 1.17.0 в отдельном Linux-окружении. Корректные значения выводятся; оба неверных default приводят к `Invalid value for variable`. В этом режиме `console` может дополнительно напечатать значение после диагностики и вернуть код 0; доказательство валидации — именно текст ошибки, не код возврата.

![Корректный IP и список](screenshots/06-ip-valid.png)

![Ошибка валидации одиночного адреса](screenshots/07-ip-invalid.png)

![Ошибка валидации списка](screenshots/08-list-invalid.png)

## Очистка после съёмки

Не создавайте ВМ специально для доказательства блокировки. Если создавали ресурсы, сначала посмотрите план удаления **именно учебной** инфраструктуры и удалите её, пока backend и доступ ещё работают. Для изолированного примера можно удалить его тестовую запись командой `terraform destroy` только внутри `05/lock-demo`. Затем удалите созданный для этого ДЗ бакет (включая его версии и маркеры удаления) и отзовите созданный статический ключ; не удаляйте существовавшие до ДЗ ресурсы. Уберите из сессии `AWS_ACCESS_KEY_ID` и `AWS_SECRET_ACCESS_KEY`. Очистка в облаке пока не подтверждена.
