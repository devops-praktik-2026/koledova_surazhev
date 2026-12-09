# Карточка 3.2: сохраняет вывод tofu в файл списка серверов для Ansible.
#
# Запуск (PowerShell, из каталога infra/terraform):
#     ./Write-Inventory.ps1
#
# Скрипт выполняет "tofu output -raw ansible_inventory" и записывает
# результат в ../ansible/inventory.ini в кодировке UTF-8 без BOM.
#
# Зачем скрипт, если можно перенаправить в файл: в Windows PowerShell 5.1
# оператор ">" пишет UTF-16, а контейнер Ansible читает файл как UTF-8.
# Файл создается через .NET с точной кодировкой — разночтений нет.
#
# Дальше в контейнере Ansible:
#     ansible-inventory -i inventory.ini --graph
#     ansible-playbook -i inventory.ini site.yml

$ErrorActionPreference = "Stop"

if (-not (Get-Command tofu -ErrorAction SilentlyContinue)) {
    throw "tofu не найден. Выполните скрипт из каталога infra/terraform на компьютере, где стоит OpenTofu."
}

if (Test-Path "$PSScriptRoot/terraform.tfstate") {
    Write-Warning "Файл состояния лежит рядом с описанием. После включения хранилища (карточка 3.3) вывод tofu берется из хранилища."
}

$inventory = tofu output -raw ansible_inventory

if ([string]::IsNullOrWhiteSpace($inventory)) {
    throw "Вывод ansible_inventory пуст. Выполните tofu apply, чтобы значение output попало в состояние."
}

$repoRoot = Split-Path $PSScriptRoot -Parent
$target = Join-Path $repoRoot "ansible\inventory.ini"

[System.IO.File]::WriteAllText($target, $inventory + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host "inventory.ini сохранен: $target"
Write-Host $inventory
