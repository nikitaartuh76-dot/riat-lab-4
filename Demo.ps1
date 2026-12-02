$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Console]::OutputEncoding

function Write-Step([string]$Title) {
    Write-Host "`n============================================================" -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
}

Push-Location $PSScriptRoot
$tempDir = $null
try {
    Write-Step "1. Содержимое проекта и GitHub Actions workflow"
    foreach ($file in @('app.py', 'test_app.py', 'requirements.txt', '.github/workflows/ci.yml')) {
        if (-not (Test-Path $file)) { throw "Отсутствует файл: $file" }
        Write-Host "`n--- $file ---" -ForegroundColor Yellow
        Get-Content $file -Encoding UTF8
    }

    Write-Step "2. Подготовка виртуального окружения (.venv) и установка зависимостей"
    $venvPython = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'
    if (-not (Test-Path $venvPython)) {
        python -m venv .venv
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось создать виртуальное окружение.' }
    }
    & $venvPython -m pip install --disable-pip-version-check -r requirements.txt
    if ($LASTEXITCODE -ne 0) { throw 'Ошибка установки зависимостей.' }

    Write-Step "3. Проверка конфигурации .github/workflows/ci.yml"
    $ciText = Get-Content '.github/workflows/ci.yml' -Raw -Encoding UTF8
    $checks = @(
        @{ Name = 'Триггер push'; Pattern = '(?m)^\s*push:' }
        @{ Name = 'Триггер pull_request'; Pattern = '(?m)^\s*pull_request:' }
        @{ Name = 'Job test'; Pattern = '(?m)^  test:' }
        @{ Name = 'Job lint'; Pattern = '(?m)^  lint:' }
        @{ Name = 'Кэширование pip'; Pattern = 'cache:\s*"?pip"?' }
        @{ Name = 'Запуск pytest'; Pattern = 'pytest' }
        @{ Name = 'Проверка стиля black --check'; Pattern = 'black --check' }
    )
    foreach ($c in $checks) {
        if ($ciText -notmatch $c.Pattern) { throw "В ci.yml не найдено: $($c.Name)" }
        Write-Host "[OK] $($c.Name)" -ForegroundColor Green
    }
    if ($ciText -match '(?m)^\s*needs:') {
        throw 'Jobs не должны зависеть друг от друга (должны идти параллельно).'
    }
    Write-Host "[OK] Параллельный запуск jobs (нет директивы needs)" -ForegroundColor Green

    Write-Step "4. Локальный прогон job 'test' (pytest)"
    & $venvPython -m pytest -v
    if ($LASTEXITCODE -ne 0) { throw 'Тесты pytest не прошли.' }

    Write-Step "5. Локальный прогон job 'lint' (black --check .)"
    & $venvPython -m black --check .
    if ($LASTEXITCODE -ne 0) { throw 'Проверка форматирования black не пройдена.' }

    Write-Step "6. Негативные сценарии (имитация падения CI)"
    $tempDir = Join-Path ([IO.Path]::GetTempPath()) ("riat_lab_4_neg_" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tempDir | Out-Null

    Write-Host "`n--- 6a. Сломанная функция add -> pytest должен упасть ---" -ForegroundColor Yellow
    @'
def add(a, b):
    return a - b
'@ | Set-Content (Join-Path $tempDir 'app.py') -Encoding UTF8
    Copy-Item 'test_app.py' (Join-Path $tempDir 'test_app.py')

    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & $venvPython -m pytest -q $tempDir
    $failTestCode = $LASTEXITCODE
    $ErrorActionPreference = $prevPref
    if ($failTestCode -eq 0) { throw 'Ожидалось падение pytest на сломанном коде.' }
    Write-Host "[OK] pytest завершился с кодом $failTestCode (CI остановит сборку)." -ForegroundColor Green

    Write-Host "`n--- 6b. Нарушенное форматирование -> black --check должен упасть ---" -ForegroundColor Yellow
    'def bad( a,b ):return a+b' | Set-Content (Join-Path $tempDir 'bad_style.py') -Encoding UTF8
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & $venvPython -m black --check (Join-Path $tempDir 'bad_style.py')
    $failLintCode = $LASTEXITCODE
    $ErrorActionPreference = $prevPref
    if ($failLintCode -eq 0) { throw 'Ожидалось падение black --check на неформатированном файле.' }
    Write-Host "[OK] black --check завершился с кодом $failLintCode (CI остановит сборку)." -ForegroundColor Green

    Write-Step "7. Проверка Git-репозитория"
    git status -sb
    Write-Host "`nПоследние коммиты:" -ForegroundColor Yellow
    git log --oneline -n 5
    $remotes = git remote -v
    if ($remotes) {
        Write-Host "`nНастроенные remote:" -ForegroundColor Yellow
        $remotes
    } else {
        Write-Host "`nRemote 'origin' ещё не добавлен. Для запуска GitHub Actions на GitHub выполните:" -ForegroundColor Yellow
        Write-Host "  git remote add origin https://github.com/<ваш-логин>/riat-lab-4.git"
        Write-Host "  git push -u origin main"
    }

    Write-Host "`nPASS: приложение, тесты pytest, форматирование black, негативные проверки и ci.yml проверены." -ForegroundColor Green
} finally {
    if ($tempDir -and (Test-Path $tempDir)) {
        Remove-Item -Recurse -Force $tempDir
    }
    Pop-Location
}
