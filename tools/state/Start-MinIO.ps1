# Карточка 3.3: запускает локальное S3-совместимое хранилище MinIO,
# где лежит файл состояния стенда OpenTofu.
#
# Запуск (PowerShell, из корня репозитория):
#     ./tools/state/Start-MinIO.ps1
#
# Скрипт спросит учебный пароль, создаст том (данные переживают перезапуск
# контейнера) и поднимет контейнер praktikum-state:
#     S3 API:  http://127.0.0.1:9000  — сюда смотрит backend в main.tf
#     Консоль: http://127.0.0.1:9001  — здесь создается bucket praktikum-state
#                                      и включается версионирование
#
# Дальше в том же терминале задать переменные для OpenTofu:
#     $env:AWS_ACCESS_KEY_ID = "praktikum"
#     $env:AWS_SECRET_ACCESS_KEY = "<пароль из шага выше>"
# и перейти в infra/terraform: tofu init -migrate-state

$ErrorActionPreference = "Stop"

# --- контейнер уже существует: просто запустить и выйти ---
$existing = docker ps -a --filter "name=praktikum-state" --format "{{.Names}}"
if ($existing -eq "praktikum-state") {
    $state = docker inspect -f "{{.State.Status}}" praktikum-state
    if ($state -ne "running") {
        docker start praktikum-state | Out-Null
    }
    Write-Host "Контейнер praktikum-state запущен:"
    Write-Host "  S3 API:  http://127.0.0.1:9000"
    Write-Host "  Консоль: http://127.0.0.1:9001 (пользователь praktikum)"
    exit 0
}

# --- первый запуск ---
$password = Read-Host "Придумайте учебный пароль для пользователя praktikum"
if ([string]::IsNullOrWhiteSpace($password)) {
    throw "Пароль не может быть пустым: он же ключ доступа к хранилищу состояния."
}

docker volume create praktikum-state-data | Out-Null

docker run -d --name praktikum-state `
  -p 9000:9000 `
  -p 9001:9001 `
  -v praktikum-state-data:/data `
  -e MINIO_ROOT_USER=praktikum `
  -e MINIO_ROOT_PASSWORD=$password `
  minio/minio:latest server /data --console-address ":9001"

Write-Host ""
Write-Host "MinIO запущен. Проверка: docker ps --filter name=praktikum-state"
Write-Host "  S3 API:  http://127.0.0.1:9000"
Write-Host "  Консоль: http://127.0.0.1:9001 (пользователь praktikum, пароль — из шага выше)"
Write-Host ""
Write-Host "Дальше в консоли MinIO:"
Write-Host "  1. Создайте bucket с именем praktikum-state"
Write-Host "  2. Включите версионирование bucket — прежние версии состояния сохраняются"
Write-Host ""
Write-Host "В этом же терминале задайте доступы и перенесите состояние:"
Write-Host '  $env:AWS_ACCESS_KEY_ID = "praktikum"'
Write-Host '  $env:AWS_SECRET_ACCESS_KEY = "<пароль>"'
Write-Host "  cd infra/terraform"
Write-Host "  tofu init -migrate-state"
