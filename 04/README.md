# Продвинутые методы работы с Terraform


## Задание 1. Две ВМ из удалённого модуля

Я дважды вызвал [удалённый модуль ВМ](https://github.com/udjin10/yandex_compute_instance/tree/0f41ce711a18cd1a0cb037f21ab3c4acc9257c88) и развернул две прерываемые машины в зоне `ru-central1-a`.

| ВМ | Метка |
| --- | --- |
| `develop-marketing-0` | `project = marketing` |
| `develop-analytics-0` | `project = analytics` |

Публичный SSH-ключ я передал через переменную `vms_ssh_root_key` в `vars` источника данных `template_file`. В [шаблоне cloud-init](src/cloud-init.yml) ключ попадает в список `ssh_authorized_keys`. Тот же шаблон устанавливает nginx на обе ВМ.

На `analytics` я подключился напрямую. Прямое подключение к публичному IP `marketing` сбрасывалось до аутентификации. Я подключился к её внутреннему IP через `analytics` с параметром `-J`. На обеих машинах cloud-init завершился, а `sudo nginx -t` вернула `test is successful`.

Вывод проверки на `analytics`.

```text
develop-analytics-0
status: done
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

![Проверка nginx на marketing через analytics](screenshots/ssh-marketing.png)

![Обе ВМ с метками в консоли Yandex Cloud](screenshots/yc-labels.png)

Через Terraform Console я проверил имя, метку и признак прерываемости ВМ из `module.marketing_vm`.

```powershell
'{ name = module.marketing_vm.all[0].name, labels = module.marketing_vm.labels, preemptible = module.marketing_vm.all[0].scheduling_policy[0].preemptible }' | terraform console
```

![Имя, метка и признак прерываемости ВМ marketing](screenshots/module-marketing.png)

## Задание 2. Локальный модуль VPC

Я перенёс сеть и подсеть из корневой конфигурации в [локальный модуль VPC](src/vpc). Модуль принимает имя сети, зону и список CIDR-блоков. Он возвращает объект подсети, из которого я передаю в оба модуля ВМ ID сети, ID подсети и зону.

```powershell
'module.vpc_dev' | terraform console
terraform-docs markdown table --output-file README.md ./vpc
```

В Terraform Console я проверил, что подсеть вернулась с зоной `ru-central1-a` и CIDR `10.0.1.0/24`. [Документация модуля](src/vpc/README.md) сгенерирована с помощью terraform-docs.

![Параметры подсети из module.vpc_dev](screenshots/module-vpc.png)

## Задание 3. Удаление из state и импорт

Сначала я вывел список записей в state, сохранил резервную копию и собрал ID четырёх созданных ресурсов в переменную `$ids`.

```powershell
terraform state list

$backup = Join-Path $env:TEMP "terraform-04-$([guid]::NewGuid()).tfstate"
Copy-Item -LiteralPath .\terraform.tfstate -Destination $backup -ErrorAction Stop

$addresses = @(
    'module.vpc_dev.yandex_vpc_network.this'
    'module.vpc_dev.yandex_vpc_subnet.this'
    'module.marketing_vm.yandex_compute_instance.vm[0]'
    'module.analytics_vm.yandex_compute_instance.vm[0]'
)

$state = terraform show -json | ConvertFrom-Json
$ids = @{}
foreach ($resource in $state.values.root_module.child_modules.resources) {
    if ($resource.mode -eq 'managed') {
        $ids[$resource.address] = $resource.values.id
    }
}
foreach ($address in $addresses) {
    if (-not $ids[$address]) { throw "В state нет ID для $address" }
}
```

![Список записей в state до удаления](screenshots/state-list.png)

Затем я удалил записи VPC и обеих ВМ из state. Команда для ВМ удалила четыре записи, включая два источника данных об образе. Сами облачные ресурсы продолжили работать.

```powershell
terraform state rm module.vpc_dev
terraform state rm module.marketing_vm module.analytics_vm
```

![Удаление записей сети и подсети из state](screenshots/state-rm-vpc.png)

![Удаление записей модулей ВМ из state](screenshots/state-rm-vm.png)

Я импортировал сеть, подсеть и обе ВМ обратно по сохранённым ID. Источники данных об образах Terraform прочитал при планировании.

```powershell
foreach ($address in $addresses) {
    Write-Host "terraform import $address $($ids[$address])"
    terraform import -no-color $address $ids[$address]
    if ($LASTEXITCODE -ne 0) { throw "Ошибка импорта: $address" }
}
terraform plan -no-color
```

![Начало импорта и успешный импорт сети](screenshots/import-vpc.png)

![Завершение импорта с ВМ analytics](screenshots/import-vm.png)

План после импорта показал `0 to add, 2 to change, 0 to destroy`. Для обеих ВМ в плане появился только флаг `allow_stopping_for_update = true`. Он разрешает провайдеру остановить ВМ, если это потребуется при будущем изменении её параметров. План не предложил пересоздавать ресурсы, и я не применял эти изменения.

![План Terraform после импорта](screenshots/plan-after-import.png)

## Удаление ресурсов

После проверки я выполнил `terraform destroy -no-color`, чтобы удалить две учебные ВМ, подсеть и сеть.

Terraform подтвердил удаление всех четырёх ресурсов строкой `Destroy complete! Resources: 4 destroyed.`

![Подтверждение удаления двух ВМ, подсети и сети](screenshots/destroy.png)
