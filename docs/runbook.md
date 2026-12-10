# Инструкция по эксплуатации и восстановлению (Runbook)

## 1. Штатная выкатка новой версии

1. Опубликовать релиз через Git-метку в ветке `main` (после прохождения проверок):
   ```bash
   git tag v0.2.0
   git push origin v0.2.0
   ```
2. Дождаться завершения workflow **«Сборка и публикация релиза»** в GitHub Actions и скопировать ожидаемый `SHA256` файла `orders-<версия>-py3-none-any.whl` из релиза (или из файла `SHA256SUMS`).
3. Запустить установку версии через контейнер управления Ansible:
   ```bash
   ansible-playbook -i inventory.ini site.yml \
     -e version=v0.2.0 \
     -e release_repository=devops-praktik-2026/koledova_surazhev \
     -e release_checksum=sha256:<ОЖИДАЕМЫЙ_SHA256>
   ```
4. Убедиться, что оба экземпляра приложения отвечают со статусом `ok` и новой версией:
   ```bash
   curl.exe --fail http://localhost:8101/health
   curl.exe --fail http://localhost:8102/health
   ```

## 2. Быстрый откат на предыдущую версию

Если новая версия работает некорректно, переключение на предыдущее уже установленное окружение выполняется без повторной загрузки пакета:

```bash
time ansible-playbook -i inventory.ini site.yml -e version=v0.1.0
```

* **Фактическое время возврата на стенде:** `21.85 с` (`real 0m21.849s`), что укладывается в требование менее 1 минуты.
* Сценарий переключает символическую ссылку `/opt/orders/current` на каталог `/opt/orders/releases/0.1.0`, перезапускает службу `orders` через Supervisor и проверяет ответ `/health`.

## 3. Типовые сбои и порядок восстановления

### Случай 1. Неверная контрольная сумма SHA256 при загрузке релиза
* **Симптомы:** задача `Скачать wheel из GitHub Release с проверкой SHA256` завершается с ошибкой `The checksum for ... did not match ...; it was ...`.
* **Влияние на сервис:** установка прерывается до переключения `/opt/orders/current`; на серверах продолжает работать предыдущая версия.
* **Восстановление:**
  1. Сверить хеш с файлом `SHA256SUMS` на странице релиза GitHub (убедиться, что приставка `sha256:` не продублирована и хеш относится к нужной версии).
  2. Повторить запуск `ansible-playbook` с корректным значением `release_checksum=sha256:<ХЕШ>`.

### Случай 2. Ручная или аварийная остановка службы `orders`
* **Симптомы:** запрос `http://localhost:8101/health` (или `:8102/health`) возвращает ошибку подключения (`Failed to connect`), при этом конфигурационные файлы и симлинк `current` не менялись.
* **Восстановление:**
  1. Запустить службу через Supervisor на проблемном узле (или на всей группе `app`):
     ```bash
     ansible -i inventory.ini app -b -m community.general.supervisorctl -a "name=orders state=started"
     ```
  2. Проверить состояние службы и журналы `/var/log/orders.log` и `/var/log/orders-error.log`.
  3. Выполнить контрольный прогон `ansible-playbook -i inventory.ini site.yml -e version=v0.1.0` и проверить `/health`.

### Случай 3. Ошибка в параметрах запуска (`/etc/supervisor/conf.d/orders.conf` или `/opt/orders/.env`)
* **Симптомы:** после ручного редактирования конфигурации служба `orders` не запускается (`ERROR (spawn error)` в `supervisorctl`), эндпоинт `/health` недоступен.
* **Восстановление:**
  1. Запустить штатный сценарий Ansible для целевой версии:
     ```bash
     ansible-playbook -i inventory.ini site.yml -e version=v0.1.0
     ```
  2. Ansible восстановит эталонный шаблон `/etc/supervisor/conf.d/orders.conf` и `/opt/orders/.env`, вызовет обработчик `Перезапустить orders` (`supervisorctl update` и `restart`) и дождётся успешного ответа `200 OK` от `/health`.