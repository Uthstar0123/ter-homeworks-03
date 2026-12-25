# Демонстрация state locking

Тест использует тот же S3-backend, что и основной проект, но отдельный уникальный ключ. В файле `main.tf` описан только встроенный локальный `terraform_data.lock_probe`. Не запускайте демонстрацию на рабочем ключе `netology-final/exam-app/terraform.tfstate`.

1. Создайте `backend.hcl` из шаблона, укажите существующий приватный бакет и новый уникальный ключ. Передайте S3-ключи через переменные окружения, как в основном проекте.
2. Выполните `terraform init "-backend-config=backend.hcl"` и `terraform plan`. Должен быть один локальный объект.
3. В том же PowerShell запустите:
```powershell
$job = Start-Job -ScriptBlock { Set-Location 'D:\bot\экзамен\lock-proof'; terraform apply -auto-approve -no-color }
Start-Sleep -Seconds 8
Receive-Job $job -Keep
terraform plan "-lock-timeout=5s"
```
4. Пока apply удерживает lock, второй план получает HTTP 412. После истечения 90 секунд `Wait-Job $job | Out-Null`, `Receive-Job $job -Keep`, `terraform plan` показывают штатное завершение и освобождение блокировки.
5. Если `terraform state list` показывает только `terraform_data.lock_probe`, удалите этот тестовый объект через `terraform destroy` **в папке lock-proof**, а не в infra.

[Фактическая ошибка блокировки](../evidence/08-lock.png).
