# Доказательства выполнения

Фактические скриншоты, полученные 25.12.2026. Секреты, содержимое state, закрытые ключи и значения паролей не отображаются.

| Файл | Что подтверждает |
|---|---|
| [01-init.png](01-init.png) | S3-backend настроен, Yandex provider 0.250.0 установлен. |
| [01-validate.png](01-validate.png) | Terraform validate успешно. |
| [01-plan.png](01-plan.png) | План: 12 add, 0 change, 0 destroy. |
| [02-apply-start.png](02-apply-start.png) | Создание VPC, подсетей, SG, ВМ, Registry, сервисного аккаунта. |
| [02-apply-complete.png](02-apply-complete.png) | Apply complete: 12 added, 0 changed, 0 destroyed. MySQL и пользователь созданы. |
| [03-cloud-init.png](03-cloud-init.png) | Cloud-init done, Docker 29.10.2, Compose v5.8.1, CA. |
| [05-registry.png](05-registry.png) | Push образа с тегом v1 и digest. |
| [06-compose-start.png](06-compose-start.png) | Registry pull, создание сети и запуск двух контейнеров. |
| [06-compose.png](06-compose.png) | Приложение healthy, nginx слушает TCP/80, Registry logout. |
| [07-local-requests.png](07-local-requests.png) | Локальный health и две реальные записи в MySQL. |
| [07-public-requests.png](07-public-requests.png) | Внешний HTTP 200 из отдельного Cloud Shell, ещё две записи, выдача четырёх записей. |
| [08-lock.png](08-lock.png) | Коллизия S3 lock на отдельном ключе, HTTP 412 и OperationTypeApply. |

Скрины — реальные результаты; дополнительные карточки ресурсов из консоли управления можно приложить отдельно.
