# Домашнее задание к занятию «Введение в Terraform»

**Студент:** Левченко Алексей.  
**Репозиторий с решением:** `ter-homeworks`  

---

## Чек-лист готовности к домашнему заданию

1. Скачан и установлен **Terraform** версии $\ge 1.12.0$.  
   Вывод команды `terraform --version`:

   ![Вывод команды terraform --version](img/01-terraform-version.png)

2. Репозиторий склонирован на локальный ПК, исходный код расположен в директории `01/src`.
3. Docker Desktop установлен и запущен.

---

## Задание 1

### 1. Переход в каталог `src` и загрузка зависимостей
Перешли в директорию `01/src` и выполнили инициализацию провайдеров командой:
```bash
terraform init
```
Все необходимые плагины (`hashicorp/random`, `kreuzwerker/docker`) были успешно загружены.

---

### 2. Анализ файла `.gitignore`
**Вопрос:** В каком terraform-файле, согласно этому `.gitignore`, допустимо сохранить личную, секретную информацию (логины, пароли, ключи, токены и т.д.)?

**Ответ:**  
Согласно файлу `.gitignore`:
```gitignore
# own secret vars store.
personal.auto.tfvars
```
Секретную информацию допустимо хранить в файле **`personal.auto.tfvars`**. 

Файлы с суффиксом `.auto.tfvars` автоматически подгружаются Terraform при выполнении команд `plan` и `apply`, а правило в `.gitignore` гарантирует, что данный файл не попадет в публичный git-репозиторий.

---

### 3. Первый запуск и поиск пароля в state-файле
Выполнили применение начальной конфигурации (`random_password`):
```bash
terraform apply -auto-approve
```
В файле `terraform.tfstate` нашли секретное содержимое созданного ресурса:
```bash
findstr "result" terraform.tfstate
```

**Ключ и значение:**
```json
"result": "JU87B2T61ReIikuQ"
```

![Секретный ключ result в terraform.tfstate](img/02-random-password-state.png)

---

### 4. Раскомментирование блока кода и устранение ошибок
Раскомментировали блок в `main.tf` (строки 29–42) и выполнили проверку синтаксиса:
```bash
terraform validate
```

#### Намеренно допущенные ошибки и их исправление:

1. **Отсутствие имени ресурса `docker_image`:**
   * *Было:* `resource "docker_image" {`
   * *Причина:* В синтаксисе HCL объявление ресурса требует два идентификатора: тип ресурса и его локальное имя (label).
   * *Исправление:* Задали имя `nginx`: `resource "docker_image" "nginx" {`.

2. **Некорректное имя ресурса `docker_container`:**
   * *Было:* `resource "docker_container" "1nginx" {`
   * *Причина:* Имена ресурсов в Terraform (HCL) не могут начинаться с цифры.
   * *Исправление:* Изменили имя на `nginx`: `resource "docker_container" "nginx" {`.

3. **Неверная интерполяция и ссылка на несуществующий ресурс:**
   * *Было:* `name = "example_${random_password.random_string_FAKE.resulT}"`
   * *Причина:* Ресурс `random_string_FAKE` отсутствует в конфигурации (в блоке объявлен `random_string`). Кроме того, имя атрибута `resulT` содержит заглавную букву `T`, тогда как идентификаторы в HCL чувствительны к регистру.
   * *Исправление:* `name = "example_${random_password.random_string.result}"`.

4. **Ссылка на образ:**
   * В блоке контейнера ссылка `image = docker_image.nginx.image_id` теперь корректно ссылается на ресурс `docker_image.nginx`.

---

### 5. Выполнение кода и проверка запуска контейнера

**Исправленный фрагмент кода `main.tf`:**
```hcl
resource "docker_image" "nginx" {
  name         = "nginx:latest"
  keep_locally = true
}

resource "docker_container" "nginx" {
  image = docker_image.nginx.image_id
  name  = "example_${random_password.random_string.result}"

  ports {
    internal = 80
    external = 9090
  }
}
```

Выполнили команду `terraform apply -auto-approve`:

![Выполнение terraform apply](img/03-terraform-apply.png)

**Вывод команды `docker ps`:**

![Вывод команды docker ps](img/03-docker-ps-example.png)

Контейнер успешно запущен с именем `example_JU87B2T61ReIikuQ` и проброшенным портом `0.0.0.0:9090->80/tcp`.

---

### 6. Замена имени контейнера на `hello_world` и ключ `-auto-approve`

В `main.tf` изменили имя контейнера:
```hcl
resource "docker_container" "nginx" {
  image = docker_image.nginx.image_id
  name  = "Hello_Worlds"

  ports {
    internal = 80
    external = 9090
  }
}
```

Применили конфигурацию:
```bash
terraform apply -auto-approve
```

![Замена контейнера через terraform apply](img/04-terraform-apply-hello-world.png)

**Вывод команды `docker ps`:**

![Вывод команды docker ps после смены имени](img/04-docker-ps-hello-world.png)

#### Ответы на вопросы:
* **В чём опасность флага `-auto-approve`?**  
  Флаг `-auto-approve` отключает обязательное интерактивное подтверждение плана изменений пользователем (`yes`). В случае ошибок в коде Terraform не остановится, чтобы показать, какие ресурсы будут изменены или удалены (например, непреднамеренное пересоздание Stateful-ресурса: базы данных, хранилища, production-кластера), что может привести к необратимой потере данных и аварии на проде.
* **Зачем нужен этот флаг?**  
  Он используется в процессах автоматизации и CI/CD пайплайнах (GitLab CI, GitHub Actions, Jenkins), где шаги выполняются агентами без участия человека и интерактивный ввод невозможен.

---

### 8. Уничтожение ресурсов
Выполнили удаление всех созданных инфраструктурных ресурсов:
```bash
terraform destroy -auto-approve
```

![Выполнение terraform destroy](img/05-terraform-destroy.png)

Убедились, что ресурсы удалены, проверив файл `terraform.tfstate`:
```bash
type terraform.tfstate
```

![Содержимое пустого terraform.tfstate](img/06-terraform-tfstate-empty.png)

В секции `"resources"` остался пустой список `[]`.

---

### 9. Объяснение: почему не был удалён docker-образ `nginx:latest`?

1. **В коде проекта:**  
   В файле `main.tf` в блоке ресурса `docker_image` явно задан параметр:
   ```hcl
   resource "docker_image" "nginx" {
     name         = "nginx:latest"
     keep_locally = true
   }
   ```

2. **Подтверждение из официальной документации [terraform провайдера docker (kreuzwerker/docker)](https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs/resources/image#keep_locally):**
   > `keep_locally` (Boolean): If true, then the Docker image won't be deleted on destroy operation. If this is false, it will delete the image from the docker local storage on destroy operation.

Параметр `keep_locally = true` указывает провайдеру сохранить образ в локальном реестре Docker при выполнении операции `terraform destroy`.
