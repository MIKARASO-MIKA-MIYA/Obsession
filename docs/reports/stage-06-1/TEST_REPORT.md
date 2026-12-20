# Испытания Stage 06.1

Godot `4.8.stable.official.6b1d9928d`, Ubuntu x86_64. Базовый SHA в журналах — `4b6b6e00124e399c9daa28e4d8384db973355e8b`. Правки незакоммиченные. Журналы содержат хэш отслеживаемого diff, а применимые проверки также контрольную сумму нового теста. У каждого независимого прогона отдельный каталог сохранения. В сценарии перезапуска второй процесс намеренно читает тот же синтетический профиль.

## Приёмочные сценарии

| № | Проверка | Результат | Доказательство |
| ---: | --- | --- | --- |
| 01 | Нет заказа | PASS. Выход закрыт, подсказка ведёт к Obsidian Arts | [Целевая регрессия](evidence/critical.log) |
| 02 | Заказ принят | PASS. Выход закрыт, подсказка направляет к мольберту | [Снимок](evidence/door-layout-fixed/01-door-points-to-easel.png) · [Лог](evidence/door-layout-fixed.log) |
| 03 | Работа COMPLETED | PASS. Выход закрыт, требуется сдать работу | [Целевая регрессия](evidence/critical.log) |
| 04 | Работа SUBMITTED | PASS. Выход закрыт, требуется прочитать ответ | [Целевая регрессия](evidence/critical.log) |
| 05 | APPROVED без RPC | PASS. Дверь и финал работают, попытка запросить недоступную выплату оставляет APPROVED | [Целевая регрессия](evidence/critical.log) · [Снимок](evidence/door-layout-fixed/02-approved-offline-finale.png) |
| 06 | Корректный PAID | PASS, локальная фикстура. В финале одна подтверждённая выплата | [Целевая регрессия](evidence/critical.log) |
| 07 | Старый преждевременный финал | PASS. Continue возвращает движение, миграция сохраняется | [Final Recovery](evidence/final_recovery.log) · [Свежий процесс](evidence/critical-fresh-process.log) |
| 08 | PAID без квитанции или при повреждении | PASS. Статус ожидания проверки, экспорт повторной заявки скрыт | [Проверки](evidence/critical.log) · [Снимок](evidence/door-layout-fixed/03-payment-review.png) |
| 09 | Квитанция другого заказа | PASS, локальная фикстура. PAID отклоняется | [Целевая регрессия](evidence/critical.log) |
| 10 | Неверная сумма | PASS, локальная фикстура и MOCK RPC. PAID отклоняется | [Целевая регрессия](evidence/critical.log) · [Wallet Receipt](evidence/wallet_receipt.log) |
| 11 | Повторный TXID | PASS, локальная фикстура и MOCK RPC. Повтор отклоняется и при различном регистре | [Целевая регрессия](evidence/critical.log) · [Wallet Receipt](evidence/wallet_receipt.log) |
| 12 | Подтверждённый платёж сохраняется | PASS, локальная фикстура. PAID читается после перезапуска и восстанавливается из журнала после незавершённого игрового сохранения | [Целевая регрессия](evidence/critical.log) · [Свежий процесс](evidence/critical-fresh-process.log) |
| 13 | Повторный Continue | PASS, локальная фикстура. Награда, квитанция и сохранение не меняются | [Свежий процесс](evidence/critical-fresh-process.log) |
| 14 | Незавершённый рисунок | PASS. Continue сохраняет группу, точку, оставшееся время и портфолио | [Свежий процесс](evidence/critical-fresh-process.log) |
| 15 | Три заказа на 1280×720 | PASS. Пейзаж без таймера, оба срочных заказа и сдача всех трёх работ | [Обычный](evidence/artist-flow-layout-1280x720.log) · [Срочные](evidence/artist-flow-functional-1280x720.log) |
| 16 | Три заказа на 1920×1080 | PASS. Пейзаж без таймера, оба срочных заказа и сдача всех трёх работ | [Обычный](evidence/artist-flow-layout-1920x1080.log) · [Срочные](evidence/artist-flow-functional-1920x1080.log) |
| 17 | Повтор срочного заказа после провала | PASS. Щелчок не запускает таймер, первый мазок запускает его, по истечении 45 с заказ доступен для повторной попытки, после неё работа сдана | [720p](evidence/artist-flow-functional-1280x720.log) · [1080p](evidence/artist-flow-functional-1920x1080.log) |
| 18 | Linux-пакет | PASS. Штатный запуск headless и графический вход с клавиатуры в квартиру из пролога | [Экспорт](evidence/linux-export.log) · [Headless](evidence/linux-package-headless.log) · [X11](evidence/linux-package-keyboard.log) |

Размеры вознаграждения проверены в каталоге базы и рабочего дерева. Пейзаж — 100 000 zatoshi (0,001 TAZ) без таймера, город — 200 000 zatoshi (0,002 TAZ) за 60 с, эмоции — 300 000 zatoshi (0,003 TAZ) за 45 с. [Каталог](evidence/catalog.log)

## Обязательные регрессии и дополнительные проверки

| Тест | Тип | Код | Журнал |
| --- | --- | ---: | --- |
| Импорт в Obsession-RC2 | AUTOMATED TEST | 0 | [Import](evidence/import-after-relocation.log) |
| Старт после переноса | AUTOMATED TEST | 0 | [Godot](evidence/launch-after-relocation.log) |
| Smoke | AUTOMATED TEST | 0 | [Smoke](evidence/smoke.log) |
| Intro | AUTOMATED TEST | 0 | [Intro](evidence/intro.log) |
| Artist State | AUTOMATED TEST | 0 | [Artist State](evidence/artist_state.log) |
| Artist Flow, layout и functional, оба разрешения | GRAPHICAL TEST | 0 / 0 / 0 / 0 | Строки 15–16 |
| Wallet Offline | AUTOMATED TEST | 0 | [Wallet Offline](evidence/wallet_offline.log) |
| Wallet Guard | MOCK RPC | 0 | [Wallet Guard](evidence/wallet_guard.log) |
| Wallet Receipt | MOCK RPC | 0 | [Wallet Receipt](evidence/wallet_receipt.log) |
| Wallet Transport | MOCK RPC, реальная петля HTTP | 0 | [Wallet Transport](evidence/wallet_transport.log) |
| Final Recovery | AUTOMATED TEST | 0 | [Final Recovery](evidence/final_recovery.log) |
| Python unittest, 6 из 6 | MOCK RPC | 0 | [Python](evidence/python.log) |
| Целевые проверки и отдельный процесс | AUTOMATED TEST, синтетические квитанции | 0 / 0 | [Первый процесс](evidence/critical.log) · [Повторный запуск](evidence/critical-fresh-process.log) |
| Контроль подхода на медленном кадре, 1080p | GRAPHICAL TEST | 1 до / 0 после | [Базовый](evidence/precise-walk-baseline.log) · [Исправленный](evidence/precise-walk-fixed.log) |
| Дверь, офлайн-финал и экран проверки выплаты | GRAPHICAL TEST, синтетическая квитанция | 0 / 0 | [Уменьшенное движение](evidence/door-layout-fixed.log) · [Стандартная анимация](evidence/door-layout-animated.log) |
| Нативный экспорт и два запуска | GRAPHICAL TEST, AUTOMATED TEST | 0 / 0 / 0 | Строка 18 |

[Индекс команд, разрешений, кодов и длительностей](evidence/RUN_INDEX.md)

## Ограничения

- Графические прогоны используют Xvfb и Mesa llvmpipe с Dummy Audio. Их нельзя использовать для оценки звука на слух и производительности аппаратной графики. Художественный редизайн и полный визуальный обход принадлежат следующему этапу.
- Для приложения в Linux-пакете собран новый PCK с текущими правками. В качестве 4.8 ELF-шаблона использован ранее проверенный локальный исполняемый файл с отдельным PCK. Журнал содержит SHA базы, хэш tracked diff и SHA-256 обоих файлов. В нативном тесте SIGTERM после снимков означает остановку окна самим тестом.
- Исторические Testnet-доказательства использованы для справки. Локальный журнал-фикстура подтверждает только восстановление игрового состояния. Свежий LIVE TESTNET и независимый MANUAL TEST на оборудовании имеют статус NOT TESTED.
- Диагностические попытки сохранены. Первый новый тест из командной строки не видел имя autoload, при повторе двух испытаний использовался уже заполненный профиль, а проверка времени в свежем процессе сначала ожидала часы без хода между кадрами. Окончательный прогон использует отдельные чистые профили, фиксирует точное сохранённое время и допускает его нормальный ход после Continue. Геометрия первой реплики двери отдельно дала FAIL и затем PASS после исправления размера панели. [Диагностика](evidence/door-layout-diagnostic.log) · [Исправленный кадр](evidence/door-layout-fixed/01-door-points-to-easel.png)


## Кадры игрового цикла

| Разрешение | Пейзаж | Срочные заказы |
| --- | --- | --- |
| 1280×720 | [Холст](evidence/artist-flow-layout-1280x720/05-drawing-normal.png) · [Готовая работа](evidence/artist-flow-layout-1280x720/07-finished-room-mountains.png) · [Сдача](evidence/artist-flow-layout-1280x720/09-submitted.png) | [Таймер города](evidence/artist-flow-functional-1280x720/05-drawing-urgent.png) · [Готовый город](evidence/artist-flow-functional-1280x720/07-finished-room-city.png) · [Готовые эмоции](evidence/artist-flow-functional-1280x720/07-finished-room-emotion.png) |
| 1920×1080 | [Холст](evidence/artist-flow-layout-1920x1080/05-drawing-normal.png) · [Готовая работа](evidence/artist-flow-layout-1920x1080/07-finished-room-mountains.png) · [Сдача](evidence/artist-flow-layout-1920x1080/09-submitted.png) | [Таймер города](evidence/artist-flow-functional-1920x1080/05-drawing-urgent.png) · [Мазок эмоций](evidence/artist-flow-functional-1920x1080/06-partial-emotion.png) · [Готовый город](evidence/artist-flow-functional-1920x1080/07-finished-room-city.png) · [Готовые эмоции](evidence/artist-flow-functional-1920x1080/07-finished-room-emotion.png) |

[Квартира в нативном Linux-пакете](evidence/linux-native/03-apartment.png) · [Телефон в нативном пакете](evidence/linux-native/05-phone.png)
