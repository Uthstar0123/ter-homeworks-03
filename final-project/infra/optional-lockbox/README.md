# Необязательно: Yandex Lockbox вместо ввода логина и пароля

Работайте с доверенного ПК оператора. В Lockbox заранее создайте секрет с текстовыми ключами `DB_USER` и `DB_PASSWORD`. Запишите ID секрета и версии (не сами значения). Нужен доступ оператора к метаданным и payload **этого секрета**. ВМ права на Lockbox не нужны. Не включайте debug/трассировку. 

Скопируйте `optional-lockbox/lockbox.tf.example` в `infra/lockbox.tf`: это opt-in проверка метаданных выбранной версии и обоих ключей официальным data source. Из локального `terraform.tfvars` **удалите db_user**, иначе файл перекроет значение из среды. В PowerShell, находясь в infra:
```powershell
$env:TF_VAR_lockbox_secret_id = Read-Host "ID секрета"
$env:TF_VAR_lockbox_version_id = Read-Host "ID текущей версии"
$env:TF_VAR_db_user = yc lockbox payload get --id $env:TF_VAR_lockbox_secret_id --version-id $env:TF_VAR_lockbox_version_id --key DB_USER
if ($LASTEXITCODE -ne 0 -or !$env:TF_VAR_db_user) { throw "Не удалось получить DB_USER" }
$env:TF_VAR_db_password = yc lockbox payload get --id $env:TF_VAR_lockbox_secret_id --version-id $env:TF_VAR_lockbox_version_id --key DB_PASSWORD
if ($LASTEXITCODE -ne 0 -or !$env:TF_VAR_db_password) { throw "Не удалось получить DB_PASSWORD" }
```
Затем обычные init, validate, plan; тот же пароль нужен во время apply и при первом развёртывании приложения. При ротации добавьте новую версию в Lockbox, укажите её ID, увеличьте `db_password_version` и синхронно обновите приложение. По завершении закройте сессию/удалите переменные. Обычный data source `yandex_lockbox_secret_version` может занести **весь payload** в state даже у sensitive-выражений. Здесь Terraform читает только метаданные, CLI получает зафиксированную версию, пароль передаётся как ephemeral в write-only аргумент провайдера; в state доступны имя пользователя и идентификаторы. Не публикуйте state.
