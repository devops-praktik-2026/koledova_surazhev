# Что описание отдаёт наружу после применения.
# Посмотреть: tofu output
#
# Главный смысл этого файла: отсюда адреса «серверов»
# будут сами попадать в список серверов для сценария настройки, и никто
# больше не будет вписывать их руками.

output "database_url" {
  description = "Готовая строка подключения к базе данных стенда"
  value       = "postgresql+psycopg://${var.db_user}:${var.db_password}@localhost:${var.db_port}/${var.db_name}"
  sensitive   = true
}

output "servers" {
  description = "Учебные «серверы»: имя, порт для входа и порт приложения"
  value = [
    for index, container in docker_container.server : {
      name     = container.name
      ssh_port = var.ssh_base_port + index
      app_port = var.app_base_port + index
    }
  ]
}

# Карточка 3.2: из этого вывода получается готовый список серверов
# для сценария настройки — адреса больше никто не вписывает руками.
#
# Сохранить в файл для Ansible (PowerShell, из каталога infra/terraform):
#     ./Write-Inventory.ps1
# Без Windows: tofu output -raw ansible_inventory > ../ansible/inventory.ini
# (в PowerShell 5.1 перенаправление пишет UTF-16 — поэтому есть скрипт,
#  он сохраняет UTF-8 без BOM, как ожидает контейнер Ansible)
#
# Проверить результат в контейнере Ansible:
#     ansible-inventory -i ../ansible/inventory.ini --graph
#
# Строки шаблона идут от начала строки: директивы %{...} вычисляются до
# дедента <<-EOT, поэтому отступ в 4 пробела внутри heredoc попал бы
# в сам inventory и ломал разбор.
output "ansible_inventory" {
  value = <<-EOT
[app]
%{for index, server in docker_container.server~}
server-${index + 1} ansible_host=host.docker.internal ansible_port=${var.ssh_base_port + index}
%{endfor~}
[app:vars]
ansible_user=deploy
ansible_python_interpreter=/usr/bin/python3
ansible_ssh_common_args='-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null'
    EOT
}
