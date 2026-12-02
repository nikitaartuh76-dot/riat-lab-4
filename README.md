# Лабораторная работа №4 — Автоматизация доставки проекта (GitHub Actions)

Реализация заданий 1 и 2 лабораторной работы №4 на Python с использованием **GitHub Actions** вместо CircleCI.

## Структура проекта

- `app.py` — простое Python-приложение с функцией `add(a, b)`.
- `test_app.py` — модульные тесты на `pytest`.
- `requirements.txt` — зависимости (`pytest`, `black`).
- `.github/workflows/ci.yml` — CI-пайплайн GitHub Actions:
  - триггеры: `push` и `pull_request` в ветку `main`, а также ручной запуск (`workflow_dispatch`);
  - два **параллельных** job: `test` (`pytest -v`) и `lint` (`black --check .`);
  - кэширование зависимостей `pip` через `actions/setup-python@v5` (`cache: "pip"`).
- `Demo.ps1` — скрипт полной локальной демонстрации лабораторной работы.

## Демонстрация

```powershell
powershell -ExecutionPolicy Bypass -File .\Demo.ps1
```

## Публикация на GitHub для запуска GitHub Actions

1. Создайте пустой публичный репозиторий на GitHub (без README).
2. Привяжите удалённый репозиторий и отправьте код:

```powershell
git remote add origin https://github.com/<ваш-логин>/riat-lab-4.git
git push -u origin main
```

3. Откройте вкладку **Actions** в репозитории и убедитесь, что оба параллельных job (`test` и `lint`) завершились со статусом **Success**.
