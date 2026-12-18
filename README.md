# Obsession
Obsession is a psychological 2D narrative adventure about ambition, greed, and moral downfall, featuring Zcash Testnet integration. Built with Godot 4 for Zcash Build Weekend.

## Zcash Build Weekend — версия 0.0.1

Рабочий первый эпизод одиночного сюжетного 2D-приключения. Название игры, монолог, диалоги и графика предварительные. Герой осматривает бедную квартиру, обнаруживает финансовые трудности и получает возможность выйти. На этом эпизод заканчивается.

## Требования

- Windows 11 и Godot 4.6.2 (проверенная версия, рендерер Compatibility).
- Git для версионирования.
- Для подключения реального кошелька — Ubuntu в WSL2 и настроенный zecd 0.11.0-rc1 в Zcash Testnet.
- Для дальнейшей работы над графикой можно использовать Krita. Blender по необходимости.

Игра запускается без дополнительных библиотек и сохраняет работоспособность без доступа к кошельку. Все игровые системы выполняются локально в Godot.

## Запуск

1. Откройте Godot Project Manager.
2. Импортируйте файл `project.godot` из корня проекта.
3. Дождитесь импорта SVG и скриптов, откройте проект, нажмите F5.
4. Выберите «Новая игра». После монолога осмотрите квартиру.

Из PowerShell в каталоге проекта можно запустить Godot напрямую. Укажите путь к установленному исполняемому файлу.

```powershell
$godot = 'C:\path\to\Godot_v4.6.2-stable_win64_console.exe'
& $godot --path .
```

| Клавиша | Действие |
|---|---|
| A / D | Движение влево / вправо |
| E | Взаимодействие с ближайшим предметом, следующая реплика |
| P | Телефон |
| M | Карта города |
| Esc | Закрыть интерфейс или открыть паузу |

Прочитайте уведомление об аренде у двери и проверьте холодильник. После двух взаимодействий выход станет доступен. У двери выберите «Выйти из квартиры». Сохранение производится после вступления, диалогов, паузы, выхода в меню и закрытия игрового окна. Игровой прогресс и настройки записываются в `user://progress.json` и `user://settings.cfg` (Windows — папка `%APPDATA%\ZcashBuildWeekend`). 

## Подключение zecd

Используется локальный работающий zecd в WSL2, настроенный на Testnet по техническому этапу 0.0.0. Для установки на новом компьютере см. [репозиторий zecd](https://github.com/zecrocks/zecd) и технический отчёт 0.0.0 капитана. Сначала необходимо запустить и синхронизировать тестовый кошелёк. RPC слушает только loopback (127.0.0.1).

В той же сессии PowerShell, из которой будет запускаться Godot, задайте путь к действующему RPC cookie и порт. Пример с условным именем пользователя и каталога кошелька

```powershell
$env:ZCASH_RPC_COOKIE_FILE = '\\wsl.localhost\Ubuntu\path\to\test-wallet\.cookie'
$env:ZCASH_RPC_PORT = '18232'
Test-Path -LiteralPath $env:ZCASH_RPC_COOKIE_FILE
& $godot --path .
```

Если запускаете редактор через команду `& $godot --editor --path .`, его игровой процесс наследует переменные окружения. Параметр порта по умолчанию — 18232. Необходим файл cookie действующего процесса, получать или копировать его в проект не требуется.

Откройте телефон (P), затем «Финансы» или «Zcash». Адаптер сначала выполняет `getblockchaininfo`, проверяет сеть `test` и синхронизацию, затем вызывает `getbalance`. Интерфейс выводит доступный баланс TAZ, состояние соединения и высоту. Кнопка «Обновить» повторяет проверку. TAZ — тестовые единицы без реальной денежной стоимости. Игровые деньги отображаются в отдельной карточке.

При недоступности сети, ошибке RPC, отсутствии cookie или синхронизации баланс остаётся недоступным. В интерфейсе отображается причина. Адрес RPC ограничен `127.0.0.1`, перенаправления запрещены, запросы асинхронные с тайм-аутом. Разрешены два RPC-метода для чтения. Секреты читаются только из внешнего файла в память и не попадают в игровые данные. Отправка платежей в 0.0.1 отсутствует.

## Структура

| Каталог | Назначение |
|---|---|
| `scenes/menu/`, `scenes/intro/` | Главное меню и вступление |
| `scenes/locations/`, `scenes/player/` | Квартира, слои локации, персонаж |
| `scripts/core/` | Состояние игры, сохранение, загрузчик JSON |
| `scripts/interactions/`, `scripts/player/`, `scripts/locations/` | Настройки объектов, движение, управление локацией |
| `scripts/dialogue/` | Диалоги, условия, ветвления, события |
| `scripts/phone/`, `scripts/map/`, `scripts/ui/` | Телефон, карта, общие UI-компоненты, пауза и настройки |
| `scripts/wallet/` | Единая точка доступа к zecd через WalletAdapter |
| `data/` | Изменяемые сценарные данные |
| `assets/art/` | Оригинальные временные SVG, отдельные слои |
| `tests/` | Автоматизированные функциональные проверки |
| `docs/` | Архитектура и результаты тестирования |

Сценарист может редактировать `data/intro.json`, `data/dialogues.json`, `data/phone.json`. Для настройки интерактивных объектов используйте `data/apartment.json`, для карты — `data/city_map.json`. Подробнее в [описании архитектуры](docs/ARCHITECTURE.md).

## Тестирование

После импорта проекта в Godot выполните тесты из PowerShell. Для игрового теста используется новый отдельный каталог, чтобы реальные сохранения игрока оставались вне теста.

```powershell
$env:ZBW_TEST_DATA_DIR = Join-Path $env:TEMP ('zbw-test-' + [guid]::NewGuid().ToString('N'))
$env:ZCASH_RPC_COOKIE_FILE = ''
& $godot --headless --path . --script res://tests/smoke_test.gd
$env:ZBW_TEST_DATA_DIR = Join-Path $env:TEMP ('zbw-intro-' + [guid]::NewGuid().ToString('N'))
& $godot --headless --path . --script res://tests/intro_test.gd
$env:ZBW_TEST_DATA_DIR = Join-Path $env:TEMP ('zbw-guard-' + [guid]::NewGuid().ToString('N'))
& $godot --headless --path . --script res://tests/wallet_guard_test.gd
$env:ZCASH_RPC_COOKIE_FILE = ''
& $godot --headless --path . --script res://tests/wallet_offline_test.gd
```

Для проверки ответа при недоступном RPC можно использовать заведомо свободный локальный порт и временный фиктивный cookie, созданный только для теста.

```powershell
$env:ZCASH_RPC_COOKIE_FILE = Join-Path $env:TEMP ('zbw-offline-' + [guid]::NewGuid().ToString('N'))
Set-Content -LiteralPath $env:ZCASH_RPC_COOKIE_FILE -Value 'test-only:offline'
$env:ZCASH_RPC_PORT = '65534'
& $godot --headless --path . --script res://tests/wallet_offline_test.gd
```

Для теста реального кошелька укажите действительный внешний путь до RPC cookie, восстановите порт своего Testnet zecd и выполните

```powershell
& $godot --headless --path . --script res://tests/wallet_live_test.gd
```

Тест проверяет фактическое получение баланса и соответствие значения в интерфейсе «Финансы». Состояние `ready` обязательно для успешного результата. Для визуального теста укажите `ZBW_SCREENSHOT_DIR` с путём к отдельному каталогу и запустите с графическим рендерером

```powershell
& $godot --path . --script res://tests/visual_check.gd
```

После тестов закройте сессию PowerShell или очистите временную переменную `ZBW_TEST_DATA_DIR` перед обычной игрой.

См. [отчёт о тестировании](docs/TEST_REPORT.md).
