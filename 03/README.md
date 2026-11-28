# Домашнее задание к занятию «Управляющие конструкции в коде Terraform»

**Студент:** Левченко Алексей  
**Ветка с решением:** `terraform-03`  
**Рабочая директория:** [`03/src`](src)

---

## Подготовка

- Работа выполнялась на **Terraform v1.17.1**, поэтому в [`providers.tf`](src/providers.tf) ограничение `required_version` обновил до `>= 1.12.0`, а также добавил провайдеры `local` и `null` и поддержку авторизации через ключ сервисного аккаунта `key.json`.
- Все виртуальные машины создавались прерываемыми (`preemptible = true`) для экономии гранта.
- Секретные данные (`cloud_id`, `folder_id`, `key.json`) исключены из репозитория в [`.gitignore`](src/.gitignore).

### Решение проблемы с квотой `network-hdd` и выбор зон доступности

При первой попытке развернуть все ВМ и диски в одной зоне `ru-central1-a` столкнулся с ограничением квоты Yandex Cloud:
`rpc error: code = ResourceExhausted desc = The limit on total size of network-hdd disks has exceeded for zone "ru-central1-a"`

![Ошибка превышения лимита network-hdd в зоне ru-central1-a](img/task_hdd_quota_error.png)

Проверил квоты в ЛК Yandex Cloud — на каждую доступную зону выделено по `20 ГБ` для `network-hdd` (в `ru-central1-b` и `ru-central1-f` квота не выделена, `ru-central1-c` выведена из эксплуатации):

![Квоты на объём HDD-дисков по зонам в Yandex Cloud](img/quota_hdd_zones.png)

Чтобы не превышать лимит `20 ГБ` на зону:
- распределил подсети и ВМ по трём рабочим зонам (`ru-central1-a`, `ru-central1-d`, `ru-central1-e`);
- для ВМ в `ru-central1-d` и `ru-central1-e` использовал платформу `standard-v3` (так как `standard-v1` в новых зонах не поддерживается) с минимальными параметрами (`2 vCPU`, `2 GB RAM`, `core_fraction = 20`);
- загрузочные диски для `web-1` и `web-2` перевёл на `network-ssd`.

---

## Задание 1

Изучил стартовый код в `03/src` и инициализировал проект:
- В [`main.tf`](src/main.tf) создаётся VPC-сеть `develop`, через `for_each` разворачиваются три подсети (`develop-ru-central1-a`, `develop-ru-central1-d`, `develop-ru-central1-e`), а также считывается образ ОС Ubuntu через `data "yandex_compute_image" "ubuntu"`.
- В [`security.tf`](src/security.tf) с помощью блоков `dynamic "ingress"` и `dynamic "egress"` создаётся группа безопасности `example_dynamic` (входящие правила: TCP `22`, `80`, `443` из `0.0.0.0/0`; исходящий трафик: TCP `0–65365`).

После выполнения `terraform apply` проверил созданные входящие правила группы безопасности в ЛК Yandex Cloud:

![Входящие правила группы безопасности в ЛК Yandex Cloud](img/task1_security_group.png)

---

## Задание 2

1. Создал файл [`for_each-vm.tf`](src/for_each-vm.tf):
   - С помощью `for_each` и переменной `each_vm` (описана в [`variables.tf`](src/variables.tf)) настроил создание двух ВМ баз данных с разными параметрами `cpu`, `ram` и `disk_volume`:
     - `main` — `2 vCPU`, `2 GB RAM`, диск `10 GB network-hdd` (зона `ru-central1-a`);
     - `replica` — `4 vCPU`, `4 GB RAM`, диск `11 GB network-hdd` (зона `ru-central1-d`).
2. Создал файл [`count-vm.tf`](src/count-vm.tf):
   - С помощью `count` описал создание двух одинаковых ВМ `web-1` и `web-2` (`name` и `hostname` формируются через `"${var.vm_web_name_prefix}-${count.index + 1}"`) с параметрами `2 vCPU`, `2 GB RAM`, `core_fraction = 20`, диск `10 GB network-ssd`, `preemptible = true` в зонах `ru-central1-a` и `ru-central1-d`.
   - Привязал группу безопасности из Задания 1 через `security_group_ids = [yandex_vpc_security_group.example.id]`.
   - Задал зависимость `depends_on = [yandex_compute_instance.db]`, чтобы ВМ `web-*` создавались после `main` и `replica`.
3. Создал файл [`locals.tf`](src/locals.tf):
   - Считал публичный SSH-ключ через `file(...)` (`~/.ssh/id_rsa.pub`, либо `~/.ssh/id_ed25519.pub` при его отсутствии) и сформировал `local.vm_metadata` на основе блока `metadata` из ДЗ 2 (`serial-port-enable` и `ssh-keys`).

---

## Задание 3

Создал файл [`disk_vm.tf`](src/disk_vm.tf):
1. Описал ресурс `yandex_compute_disk.storage_disks` с мета-аргументом `count = 3` для создания трёх одинаковых дисков по `1 ГБ` (`storage-disk-1`, `storage-disk-2`, `storage-disk-3`) в зоне `ru-central1-e`.
2. В этом же файле описал одиночную ВМ `yandex_compute_instance.storage` (без `count` и `for_each`) в зоне `ru-central1-e`.
3. Подключил к ней все три диска через блок `dynamic "secondary_disk"` и `for_each = { for disk in yandex_compute_disk.storage_disks : disk.name => disk }`.

---

## Задание 4

Создал шаблон [`hosts.tftpl`](src/hosts.tftpl) и файл [`ansible.tf`](src/ansible.tf):
- Ресурс `local_file.hosts_cfg` с помощью `templatefile("${path.module}/hosts.tftpl", ...)` формирует динамический inventory `hosts.ini` для трёх групп (`webservers`, `databases`, `storage`), обрабатывая произвольное количество ВМ в каждой группе и выводя `ansible_host` и `fqdn`.

Содержимое сгенерированного файла `hosts.ini` после `terraform apply`:

```ini
[webservers]
web-1 ansible_host=89.169.136.112 fqdn=web-1.ru-central1.internal
web-2 ansible_host=81.26.182.35 fqdn=web-2.ru-central1.internal

[databases]
main ansible_host=51.250.5.248 fqdn=main.ru-central1.internal
replica ansible_host=153.51.160.38 fqdn=replica.ru-central1.internal

[storage]
storage ansible_host=153.51.114.188 fqdn=storage.ru-central1.internal
```

![Содержимое hosts.ini](img/task4_hosts_ini.png)

---

## Удаление ресурсов

После проверки и снятия всех скриншотов удалил всю созданную инфраструктуру командой `terraform destroy`:

![Удаление ресурсов](img/task4_destroy.png)

---

## Дополнительные задания (со звёздочкой*)

### Задание 5*

В файле [`outputs.tf`](src/outputs.tf) добавил `output "vms_info"`, который итерируется по ресурсам `count` (`yandex_compute_instance.web`) и `for_each` (`values(yandex_compute_instance.db)`) и возвращает список словарей с полями `name`, `id` и `fqdn`:

```hcl
output "vms_info" {
  description = "List of VMs created using count and for_each"
  value = [
    for vm in concat(yandex_compute_instance.web, values(yandex_compute_instance.db)) : {
      name = vm.name
      id   = vm.id
      fqdn = vm.fqdn
    }
  ]
}
```

Вывод после `terraform apply`:

![Вывод terraform apply и vms_info](img/task5_terraform_output.png)

---

### Задание 6*

1. В [`ansible.tf`](src/ansible.tf) добавил ресурс `null_resource.web_hosts_provision` с `provisioner "local-exec"` для запуска `ansible-playbook` (переключатель `var.web_provision`, по умолчанию `false`), а также подготовил [`test.yml`](src/test.yml) и [`ansible.cfg`](src/ansible.cfg).
2. Модифицировал [`hosts.tftpl`](src/hosts.tftpl) — при отключении внешнего IP (`nat = false`) функция `coalesce(...)` автоматически подставляет внутренний адрес ВМ:
   ```hcl
   ansible_host=${coalesce(i["network_interface"][0]["nat_ip_address"], i["network_interface"][0]["ip_address"])}
   ```

---

### Задание 7*

Для удаления 3-го элемента (индекс `2`) из `subnet_ids` и `subnet_zones` в `local.vpc` использовал `merge` и фильтрацию по индексу в `for`:

```hcl
merge(local.vpc, {
  subnet_ids   = [for i, v in local.vpc.subnet_ids : v if i != 2]
  subnet_zones = [for i, v in local.vpc.subnet_zones : v if i != 2]
})
```

Результат проверки в `terraform console`:
```hcl
{
  "network_id" = "enp7i560tb28nageq0cc"
  "subnet_ids" = [
    "e9b0le401619ngf4h68n",
    "e2lbar6u8b2ftd7f5hia",
    "fl8ner8rjsio6rcpcf0h",
  ]
  "subnet_zones" = [
    "ru-central1-a",
    "ru-central1-b",
    "ru-central1-d",
  ]
}
```

---

### Задание 8*

При проверке исходного шаблона через `terraform console` получил ошибку на 3-й строке:
```text
Error: Error in function call
Call to function "templatefile" failed:
...:3,85-86: Invalid character; This character is not used within the language., and 1 other diagnostic(s).
```

**Найденные ошибки:**
1. После `i["network_interface"][0]["nat_ip_address"]` пропущена закрывающая скобка `}`, из-за чего `platform_id=${...}` оказался внутри первой интерполяции `${...}`, а в конце строки появилась лишняя `}`.
2. В ключе `i["platform_id "]` был лишний пробел после имени атрибута.
3. Заменил `%{~ for ... ~}` на `%{for i in webservers~}`, чтобы не удалялся перевод строки после `[webservers]`.

**Исправленный шаблон:**
```hcl
[webservers]
%{for i in webservers~}
${i["name"]} ansible_host=${i["network_interface"][0]["nat_ip_address"]} platform_id=${i["platform_id"]}
%{endfor~}
```

---

### Задание 9*

1. Список от `"rc01"` до `"rc99"`:
   ```hcl
   [for i in range(1, 100) : format("rc%02d", i)]
   ```
2. Список от `"rc01"` до `"rc96"`, пропуская номера, заканчивающиеся на `"0"`, `"7"`, `"8"`, `"9"`, кроме `"rc19"`:
   ```hcl
   [for i in range(1, 97) : format("rc%02d", i) if (!contains([0, 7, 8, 9], i % 10)) || i == 19]
   ```
