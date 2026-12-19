# Stage 01 — Zcash Testnet Foundation

19 декабря 2026, UTC+5. Ubuntu 26.04.1 LTS, x86_64, Godot 4.8.stable.official.6b1d9928d.

## Git и окружение

Ветка `main`, SHA `6d51622c8cbb12a5740966efb013aa11da6cb7d2`. До начала присутствовали 19 изменений `.import`, изменение `project.godot` и отчёт Stage 00 вне индекса. Импорт и запуск Godot выполнялись в отдельной копии текущего рабочего дерева. В репозитории добавлен отчёт этого этапа.

Использован официальный архив zecd 0.11.0-rc1 Linux amd64. Архив проверен по SHA256SUMS того же релиза и распакован без системной установки. Выбрана версия из README, поскольку её JSON-RPC 1.0 с HTTP Basic и cookie соответствует WalletAdapter. Для блоков использован публичный lightwalletd `testnet.zec.rocks:443` по TLS. Это позволило проверить живую цепь без установки и синхронизации полной ноды Zebra. Данные цепи и доступность зависят от этого провайдера. Zingolib просмотрен как резерв из задания. Переход на него не потребовался. [Релиз zecd](https://github.com/zecrocks/zecd/releases/tag/v0.11.0-rc1) · [Документация zecd](https://zecd.org/quickstart.html) · [Сервер Testnet](https://hosh.zec.rocks/zec/testnet.zec.rocks%3A443) · [Zingolib](https://github.com/zingolabs/zingolib)

## Результаты сети и Faucet

- `chain-info` сверил настроенную и удалённую цепь `test`, вершину 4 763 109, birthday нового кошелька 4 763 009, ветку 42e13092. Проба заняла 1 316 мс.
- Новый кошелёк `default` находится в `/tmp/obs-stage01/wallet` вне проекта. RPC слушает `127.0.0.1:18232`, что проверено через `ss`. Секретные файлы имеют режим 0600, каталог — 0700.
- До выдачи TAZ локальный `getblockchaininfo` показал `chain=test`, `blocks=headers=4763111`, `initialblockdownload=false`, `verificationprogress=1.0` и непустой хеш блока. Исходный `getbalance` равен 0.
- Один запрос Faucet в 22:31:33 получил HTTP 202, затем `sent` и `broadcastOk=3/3`. Вмешательство в браузере не потребовалось. Страницы Faucet и Applied Zcash открылись прямым HTTPS-запросом после ошибки доступа через web-инструмент. [Valar Faucet](https://faucet.testnet.valargroup.dev/) · [Applied Zcash](https://appliedzcash.com/) · [Техническое руководство Build Weekend](https://buildz.cash/guides/TECHNICAL-GUIDE.md)
- TXID `15d6c547d7f46a9e902ce7fc3422e49cc87f9ce1269636382b3b86e3d2296057`. `gettransaction` подтвердил `category=receive`, 0,125 TAZ, shielded-пул `ironwood` и точное совпадение адреса с новым Unified Address `utest1eah3…ue2qu82`. Полный адрес хранится локально в `wallet/receive.json`. Транзакция включена в блок 4 763 115 с хешем `00003dfd8763d995888917378131f34db1e8a8dc177c9a9e754c5aa62bd34d55`.
- При первом подтверждении `getbalances.mine.untrusted_pending` был 0,125, а `getbalance` оставался 0. WalletAdapter показывает доступный баланс. Без аргументов zecd применяет политику подтверждений кошелька, по умолчанию 10 для сторонних поступлений. [Семантика баланса zecd](https://zecd.org/rpc/wallet-balances.html)

## Воспроизведение

Настройка нового стенда. Для возобновления этого этапа использовать уже созданный кошелёк и существующий TXID. Каталог в /tmp может быть очищен ОС. Для долгого хранения выбрать каталог с режимом 0700 вне репозитория.

~~~bash
umask 077
stage_root="$(mktemp -d /tmp/obs-zcash.XXXXXXXX)"
cd "$stage_root"
version=0.11.0-rc1
archive="zecd-${version}-linux-amd64.tar.gz"
release="https://github.com/zecrocks/zecd/releases/download/v${version}"
curl -fsSLO "$release/$archive" &&
curl -fsSLO "$release/SHA256SUMS" &&
awk -v name="$archive" '$2 == name || $2 == "*" name' SHA256SUMS | sha256sum --check - &&
tar -xzf "$archive"
# Продолжить только после успешной проверки и распаковки.
zecd="$stage_root/zecd-${version}-linux-amd64/zecd"
"$zecd" --version
mkdir -m 700 "$stage_root/wallet"
args=(--datadir "$stage_root/wallet" --testnet --server https://testnet.zec.rocks:443)
timeout 20 "$zecd" "${args[@]}" chain-info
# Продолжить после OK и chain=test. Вывод init содержит секреты.
"$zecd" "${args[@]}" init --wallet default >"$stage_root/wallet/init.private.log" 2>&1
"$zecd" "${args[@]}" --rpcbind 127.0.0.1 --rpcport 18232 run
~~~

В отдельном терминале задать `stage_root` созданным путём. Для текущего стенда использовать `/tmp/obs-stage01`. Вспомогательный вызов читает cookie в память без вывода и без аргумента процесса с паролем.

~~~bash
zecd_rpc() {
  python3 - "$stage_root/wallet/.cookie" "$@" <<'PY'
import base64
import json
from pathlib import Path
import sys
import urllib.request

cookie = base64.b64encode(Path(sys.argv[1]).read_bytes().strip()).decode()
method = sys.argv[2]
params = json.loads(sys.argv[3]) if len(sys.argv) > 3 else []
request = urllib.request.Request(
    "http://127.0.0.1:18232/",
    json.dumps(dict(jsonrpc="1.0", id="stage01", method=method, params=params)).encode(),
    {"Authorization": "Basic " + cookie, "Content-Type": "application/json"},
)
client = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with client.open(request, timeout=8) as response:
    reply = json.load(response)
if reply.get("error") is not None:
    raise SystemExit(reply["error"])
print(json.dumps(reply["result"]))
PY
}
zecd_rpc getblockchaininfo
zecd_rpc getbalance
~~~

В новом кошельке создать адрес вызовом `zecd_rpc getnewaddress` после проверки сети и синхронизации. Ввести полученный `utest1…` на странице Valar, нажать Request один раз и сохранить TXID. Если форма потребует CAPTCHA, выполнить её в браузере. Для уже использованного адреса повторная выдача не нужна. Сверить `zecd_rpc gettransaction '["<TXID>"]'`, поля `details`, `confirmations`, затем `getbalances` и `getbalance`. Публичный обозреватель может подтвердить включение TXID, а shielded-сумму и получателя здесь подтверждает кошелёк.

Запуск штатной проверки на отдельной копии игры

~~~bash
cd /home/adil/Projects/Obsession
game_copy="$(mktemp -d /tmp/obs-godot.XXXXXXXX)"
cp -r project.godot assets data scenes scripts tests "$game_copy/"
cd "$game_copy"
godot --headless --import
ZBW_TEST_DATA_DIR="$(mktemp -d)" ZCASH_RPC_COOKIE_FILE="$stage_root/wallet/.cookie" \
  ZCASH_RPC_PORT=18232 godot --headless -s tests/wallet_live_test.gd
~~~

## Live-тест и время

Получение подтвердилось при штатной политике. Для проверки доступного баланса без ожидания десяти блоков тот же тестовый кошелёк перезапущен с отдельным файлом `wallet/demo-testnet.toml`. Порог применён только к этому стенду, параметры WalletAdapter остались прежними. Для повторения добавить `--conf "$stage_root/wallet/demo-testnet.toml"` к команде запуска zecd и дождаться окончания сканирования.

~~~toml
[spend]
trusted_confirmations = 3
untrusted_confirmations = 3
~~~

В 22:34:52 кошелёк показал 6 подтверждений, `blocks=headers=4763120`, `initialblockdownload=false`, `getbalance=0.125`. Для окончательной проверки сравнивались сумма из RPC и точная строка вывода штатного теста. Сам штатный тест проверяет совпадение телефона и адаптера, включая нулевой баланс.

| Проверка | Фактический результат | Код |
|---|---|---:|
| Импорт копии Godot 4.8 | Импорт завершён | 0 |
| `wallet_guard_test.gd` | Проверки неправильной сети, синхронизации и баланса пройдены | 0 |
| `wallet_offline_test.gd` | Без конфигурации статус `unconfigured`, баланс недоступен | 0 |
| `wallet_live_test.gd` сразу после отправки Faucet | `ready`, `0.00000000 TAZ`, `FINANCE_UI=PASS` | 0 |
| `wallet_live_test.gd` после перезапуска при смене высоты | `syncing`, баланс скрыт, `FINANCE_UI=FAIL` | 1 |
| `wallet_live_test.gd` после завершения сканирования | `ready`, высота 4 763 120, `0.12500000 TAZ`, `FINANCE_UI=PASS` | 0 |

Для guard и offline используется `ZBW_TEST_DATA_DIR="$(mktemp -d)" godot --headless -s tests/<имя>.gd` с отключёнными переменными RPC. Проверки выполнялись в копии. Прохождение игры целиком на этом этапе не повторялось.

От первой попытки в 22:29:40 до синхронизированного кошелька прошло около двух минут, до запроса Faucet — 1 мин 53 с, до успешного теста с ненулевой суммой — 5 мин 12 с. Между запросом Faucet и успешным тестом прошло 3 мин 19 с. Время подтверждений зависит от блоков и состояния lightwalletd.

## Приёмка

| Критерий | Статус | Подтверждение |
|---|---|---|
| AC-01 — клиент Ubuntu | PASS | zecd 0.11.0-rc1 amd64, нативный запуск и живой RPC |
| AC-02 — Testnet | PASS | Upstream и локальный RPC вернули `test` |
| AC-03 — синхронизация | PASS | 4 763 120 / 4 763 120, IBD false |
| AC-04 — отдельный адрес | PASS | Новый Unified Address нового кошелька |
| AC-05 — тестовые средства | PASS | Один запрос Faucet, получено 0,125 TAZ |
| AC-06 — TXID | PASS | Совпали TXID Faucet, получатель и входящий выход кошелька, 6 подтверждений |
| AC-07 — баланс | PASS | `getbalance=0.125` при указанном пороге изолированного профиля |
| AC-08 — WalletAdapter | PASS | Штатный live-тест сравнил телефон с адаптером, сумма сверена с zecd |
| AC-09 — секреты вне Git | PASS | Каталог кошелька, cookie и закрытые журналы в /tmp, по сравнению с исходным Git-статусом добавлен только отчёт |
| AC-10 — инструкция | PASS | Закреплённый релиз, проверка архива, настройка, RPC и тесты выше |

## Риски и Stage 02

- У zecd здесь prerelease, а lightwalletd — внешний источник цепи. Закрепить версию на демонстрацию и заранее проверить высоту, свежесть вершины и поле синхронизации. При смене блока live-тест может застать `syncing`; сначала дождаться актуальной вершины.
- В телефоне полезно обозначить `getbalance` как «Доступно» и отдельно показывать поступление в ожидании. Для сюжетного события проверять конкретный TXID, получателя, сумму и глубину, хранить факт зачёта, чтобы повторное обновление не вызывало событие второй раз.
- Средства и ключи текущего тестового стенда находятся в /tmp. Для продолжения перенести весь стенд в закрытый постоянный каталог после штатной остановки, если кошелёк нужен после очистки /tmp. В демонстрации использовать отдельный Testnet-профиль и доступ на чтение, где его поддерживает выбранная конфигурация.
- Повтор с исходной политикой на глубине 10 блоков остаётся отдельной проверкой. Ненулевой баланс в этом отчёте подтверждён на профиле с тремя подтверждениями.

**Итог — PASS.** Подтверждены получение TAZ на shielded-адрес и показ доступного остатка в Obsession.
