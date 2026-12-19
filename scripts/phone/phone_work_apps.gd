extends RefCounted

const ArtistCatalog = preload("res://scripts/artist/catalog.gd")
const FAUCET := "https://faucet.testnet.valargroup.dev/"
const AUDIENCES := ["Владелец", "Участник", "Наблюдатель"]
const STATUS := {"pending": "Ожидание", "confirmed": "Подтверждено",
	"failed": "Отклонено", "unavailable": "Недоступно"}

var phone: Control
var busy := false
var wallet_note := ""
var work_note := ""
var history: Dictionary = {}
var audience := 0
var shielded := true


func _init(owner: Control) -> void:
	phone = owner


func _button(id: String, title: String, action: Callable) -> Button:
	var button := UiStyle.quiet_button(title, 14)
	button.name = id
	button.pressed.connect(action)
	button.disabled = busy
	phone.body.add_child(button)
	return button


func _card(title: String, text: String) -> void:
	phone._card(title, text)


func _redraw(section: String) -> void:
	if is_instance_valid(phone) and phone.section == section:
		phone.show_section(section, false)


func render_work() -> void:
	GameState.recover_work_receipt()
	_render_artist_orders(false)
	var work := GameState.work
	_card("Работа · сверка выписки",
		"Сообщение диспетчера: «Сверьте бумажный счёт на рабочем столе. После проверки получите тестовые 0,02 TAZ и отметку о выполнении».")
	if not work_note.is_empty():
		_card("Задание", work_note)
	if work.is_empty():
		if GameState.has_flag("rent_notice_read"):
			_button("AcceptWork", "Взять задание", func():
				work_note = "" if GameState.accept_work() else "Не удалось сохранить задание."
				_redraw("work"))
		else:
			_card("Задание недоступно", "Сначала прочитайте уведомление у входной двери.")
		return
	if not work.reviewed:
		_card("Задание принято", "Вернитесь к письменному столу в кабинете и осмотрите бумаги.")
		return
	var request := WalletAdapter.receipt_request(work.request_id)
	if not work.rewarded:
		_card("Бумаги сверены", "Ожидается 2 000 000 zatoshi · 10 подтверждений Testnet.")
		if request.get("status") == "unavailable":
			_card("Журнал недоступен", "Проверьте сохранение и повторите.")
		elif not request.has("address"):
			_button("IssueWorkAddress", "Создать адрес вознаграждения", _issue)
		else:
			_button("OpenWorkWallet", "Открыть Zcash Wallet", func(): phone.show_section("zcash"))
		return
	_card("Подтверждено · ответ диспетчера",
		"«Работа принята. Для архива хватит номера заказа. Можно также приложить выписку целиком».\nВы выбираете, что покажет герой. Это внутриигровой ответ.")
	match work.decision:
		"":
			_button("OpenPrivacy", "Проверить видимость данных", func(): phone.show_section("privacy"))
			_button("ShareReference", "Передать только номер заказа", _choose.bind("reference"))
			_button("ShareStatement", "Передать полную выписку", _choose.bind("statement"))
		"reference":
			_card("Раскрытие · номер заказа", "«Номер принят. Финансовые записи остаются у вас».
Задание закрыто.")
		"statement":
			_card("Раскрытие · выписка", "«Выписка принята. Теперь архив увидит и остальные суммы из неё».
Задание закрыто.")


func _choose(choice: String) -> void:
	work_note = "" if GameState.choose_work_disclosure(choice) else "Не удалось сохранить выбор."
	_redraw("work")


func _issue() -> void:
	if busy:
		return
	busy = true
	var id := str(GameState.work.request_id)
	var result := await WalletAdapter.create_receipt_request(id, GameState.WORK_AMOUNT_ZAT, GameState.WORK_CONFIRMATIONS)
	busy = false
	work_note = "" if result.has("address") else _description(result)
	_redraw("work")


func render_wallet() -> void:
	if not wallet_note.is_empty():
		_card("Проверка поступления", wallet_note)
	_render_artist_orders(true)
	_card("Zcash Wallet · LIVE TESTNET", "TAZ — тестовые средства. Доступный баланс учитывает политику подтверждений. Получение не требует исходящего баланса.")
	var id := str(GameState.work.get("request_id", ""))
	var request := WalletAdapter.receipt_request(id) if not id.is_empty() else {}
	if request.has("address"):
		_card("Адрес задания · " + STATUS.get(request.status, request.status),
			"Ожидается 0,02000000 TAZ · 10 подтверждений.
" + request.address)
		_button("CopyWorkAddress", "Копировать адрес", func(): DisplayServer.clipboard_set(request.address))
		_button("OpenFaucet", "Valar Faucet", func(): OS.shell_open(FAUCET))
		_card("Получение", "Faucet обычно выдаёт 0,125 TAZ. Для задания нужен перевод ровно 0,02 TAZ с пополненного тестового кошелька. Faucet можно использовать для пополнения кошелька отправителя.")
		if request.status == "confirmed":
			_card("TXID задания", request.txid)
		else:
			var input := LineEdit.new()
			input.name = "ReceiptTxid"
			input.placeholder_text = "TXID перевода"
			input.text = request.txid
			input.max_length = 64
			phone.body.add_child(input)
			_button("VerifyReceipt", "Проверить поступление", func(): _verify(id, input.text.strip_edges()))
	_button("RefreshHistory", "Обновить историю", _load_history)
	if history.get("status") == "available":
		if history.receipts.is_empty():
			_card("История LIVE TESTNET", "Входящих операций пока нет.")
		for receipt in history.receipts:
			var amount: int = receipt.amount_zat
			_card("Входящее · %s · %s" % [receipt.pool, STATUS.get(receipt.status, receipt.status)],
				"%d zatoshi · %d подтверждений\n%s" % [amount, receipt.confirmations, receipt.txid])
	elif not history.is_empty():
		_card("История LIVE TESTNET", "Недоступна. Обновите после подключения и синхронизации.")


func _verify(id: String, txid: String) -> void:
	if busy:
		return
	busy = true
	var result := await WalletAdapter.check_receipt_request(id, txid)
	busy = false
	wallet_note = _description(result)
	if GameState.work.get("request_id") == id and result.status == "confirmed":
		GameState.recover_work_receipt()
		if not GameState.work.rewarded:
			wallet_note += " Не удалось сохранить игровой результат. Повторите проверку."
	_redraw("zcash")


func _load_history() -> void:
	if busy:
		return
	busy = true
	history = await WalletAdapter.incoming_transactions(10)
	busy = false
	_redraw("zcash")


func _description(result: Dictionary) -> String:
	match result.get("reason", ""):
		"wrong_amount": return "Сумма отличается от ожидаемой. Требуется ровно 2 000 000 zatoshi."
		"wrong_recipient": return "Перевод не поступил на адрес этого задания."
		"unknown_txid": return "Кошелёк ещё не видит этот TXID. Проверьте его и повторите позже."
		"invalid_query", "awaiting_txid": return "Введите TXID из 64 шестнадцатеричных символов."
		"txid_already_used": return "Этот перевод уже зачтён."
		"storage", "storage_lock": return "Журнал недоступен. Повторите после восстановления записи."
		"busy": return "Идёт обновление. Повторите позже."
	if result.status == "unavailable":
		return "Данные недоступны. Проверьте локальный RPC и синхронизацию. " + WalletAdapter.detail
	if result.has("confirmations"):
		return "%s · %d / %d подтверждений" % [STATUS.get(result.status, result.status),
			result.confirmations, GameState.WORK_CONFIRMATIONS]
	return STATUS.get(result.status, result.status)


func render_privacy() -> void:
	_card("Privacy Monitor · учебная модель",
		"Два примера видимости. Суммы и адреса ниже вымышлены. Выберите сторону наблюдения.")
	_button("ToggleTransactionType", "Тип · " + ("полностью shielded" if shielded else "полностью прозрачная"),
		func(): shielded = not shielded; _redraw("privacy"))
	_button("ToggleObserver", "Вид · " + AUDIENCES[audience],
		func(): audience = (audience + 1) % AUDIENCES.size(); _redraw("privacy"))
	var sender := "Тестовый адрес A"
	var recipient := "Тестовый адрес B"
	var amount := "2 000 000 zatoshi"
	if shielded:
		sender = "Свой кошелёк (в этой модели)" if audience == 0 else "Личность отправителя из цепи неизвестна"
		recipient = "Получатель, указанный отправителем" if audience == 0 else "Свой кошелёк"
		if audience == 2:
			recipient = "Скрыт публичной цепью"
			amount = "Скрыта публичной цепью"
	_card(AUDIENCES[audience], "Отправитель · %s\nПолучатель · %s\nСумма · %s\nTXID · публичный идентификатор\nСтатус · пример с включением в блок" % [sender, recipient, amount])
	_card("Границы видимости", "Время и активность в блоках могут быть заметны. Прозрачные входы и выходы видны. IP, переписка и выписки могут раскрыть связь с человеком. Доступ к кошельку или его данным меняет видимость.")
	for id in ArtistCatalog.ORDERS:
		if GameState.artist_order(id).status == "PAID":
			_card("LIVE TESTNET · " + ArtistCatalog.ORDERS[id].title,
				"Художник видит адрес получателя и сумму в своём кошельке. Shielded-выход не публикует эти поля. При пересылке квитанции клиенту состав раскрываемых данных выбирает художник.")
	if GameState.work.get("rewarded", false):
		_card("LIVE TESTNET · поступление задания", "Кошелёк подтвердил shielded-выход на адрес героя. Полный вид других входов и выходов из этой записи неизвестен.")
		_button("ReturnToWork", "Вернуться к ответу диспетчера", func(): phone.show_section("work"))


func _render_artist_orders(wallet_view: bool) -> void:
	for id in ArtistCatalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status == "AVAILABLE" or (wallet_view and order.status not in ["PAYMENT_PENDING", "PAID"]):
			continue
		var title: String = ArtistCatalog.ORDERS[id].title
		var receipt := WalletAdapter.receipt_request(order.request_id)
		var description: String = ArtistCatalog.amount_text(id) + " · " + ArtistCatalog.LABELS[order.status]
		if order.status == "PAID":
			description += "\nВыплата получена · не менее %d подтверждений\n%s" % [GameState.ARTIST_CONFIRMATIONS, order.txid]
		elif wallet_view and receipt.has("address"):
			description += "\n" + str(receipt.address)
			if not receipt.txid.is_empty():
				description += "\nTXID · " + str(receipt.txid)
		_card("Obsidian Arts · " + title, description)
		if wallet_view and order.status == "PAYMENT_PENDING" and receipt.has("address"):
			_button("CopyArtist_" + id, "Копировать адрес", func(): DisplayServer.clipboard_set(receipt.address))
			_button("ExportArtist_" + id, "Копировать заявку для заказчика", func():
				DisplayServer.clipboard_set(JSON.stringify({"request_id": order.request_id,
					"address": receipt.address, "amount_zat": receipt.amount_zat})))
			var input := LineEdit.new()
			input.name = "ArtistTxid_" + id
			input.max_length = 64
			input.placeholder_text = "TXID или поиск по адресу"
			input.text = receipt.txid
			phone.body.add_child(input)
			_button("CheckArtist_" + id, "Проверить выплату", func(): _check_artist(id, input.text.strip_edges()))


func _check_artist(id: String, txid: String) -> void:
	if busy:
		return
	busy = true
	var result := await GameState.check_artist_payment(id, txid)
	busy = false
	var count: int = int(result.get("confirmations", -1))
	if result.status == "confirmed":
		wallet_note = "Выплата получена." if GameState.artist_order(id).status == "PAID" else "Запись не сохранена. Обновите выплату."
	elif result.status == "pending" and count >= 0:
		wallet_note = "Ожидание · %d / %d подтверждений" % [count, GameState.ARTIST_CONFIRMATIONS]
	elif result.get("reason") == "ambiguous_history":
		wallet_note = "Найдено несколько поступлений. Укажите TXID из квитанции заказчика."
	elif result.get("reason") == "wrong_amount":
		wallet_note = "Сумма не совпадает. Ожидается " + ArtistCatalog.amount_text(id)
	else:
		wallet_note = _description(result)
	_redraw("zcash")
