extends RefCounted

const ArtistCatalog = preload("res://scripts/artist/catalog.gd")
const FAUCET := "https://faucet.testnet.valargroup.dev/"
const PUBLIC_SNAPSHOT_PATH := "res://data/privacy_testnet.json"
const AUDIENCES := ["Владелец", "Участник", "Наблюдатель"]
const STATUS := {"pending": "Ожидание", "confirmed": "Подтверждено",
	"failed": "Отклонено", "unavailable": "Недоступно"}

var phone: Control
var busy := false
var wallet_note := ""
var work_note := ""
var history: Dictionary = {}
var audience := 0
var selected_artist := ""
var privacy_artist := ""
var show_public_snapshot := false
var public_examples := StoryContent.read_dictionary(PUBLIC_SNAPSHOT_PATH)
var privacy_receipt: Dictionary = {}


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
	var actions := UiStyle.hbox(8)
	phone.body.add_child(actions)
	var history_button := UiStyle.quiet_button("Обновить историю", 14)
	history_button.name = "RefreshHistory"
	history_button.disabled = busy
	history_button.pressed.connect(_load_history)
	actions.add_child(history_button)
	if not history.is_empty():
		var clear := UiStyle.quiet_button("Скрыть историю", 14)
		clear.pressed.connect(func(): history.clear(); _redraw("zcash"))
		actions.add_child(clear)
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
	if audience == 2 and show_public_snapshot:
		_card("Privacy Monitor · публичный Testnet", "Сохранённый снимок двух подтверждённых операций из открытого обозревателя.")
	else:
		_card("Privacy Monitor", "Выберите, кто смотрит на платёж.")
	var roles := UiStyle.hbox(8)
	phone.body.add_child(roles)
	for index in AUDIENCES.size():
		var role := UiStyle.quiet_button(AUDIENCES[index], 15)
		role.name = "PrivacyRole" + str(index)
		role.disabled = index == audience
		role.pressed.connect(_set_audience.bind(index))
		roles.add_child(role)
	# Keep the original keyboard/test affordance as a separate next-role control.
	var next := UiStyle.quiet_button("Следующая роль", 14)
	next.name = "ToggleObserver"
	next.pressed.connect(func(): _set_audience((audience + 1) % AUDIENCES.size()))
	roles.add_child(next)
	if audience == 2 and not public_examples.is_empty():
		_button("TogglePublicEvidence", "Учебная модель" if show_public_snapshot else "Публичные данные Testnet",
			func(): show_public_snapshot = not show_public_snapshot; _redraw("privacy"))
	_render_privacy_wallet()
	if audience == 2 and show_public_snapshot and not public_examples.is_empty():
		_render_public_evidence()
	else:
		_render_privacy_model()
	_card("Границы приватности", "Экранирование защищает данные внутри транзакции. Публичный TXID позволяет отследить включение в блок. Переписка, выписки и данные, оставленные в сервисах, могут раскрыть связь. Абсолютной анонимности это не даёт.")


func _render_privacy_model() -> void:
	_card("Учебная модель ролей", "Адреса и суммы условны. Модель не получает данные из RPC.")
	var columns := UiStyle.hbox(10)
	phone.body.add_child(columns)
	_privacy_column(columns, "Полностью прозрачная",
		["Публичный адрес A", "Публичный адрес B", "0,001 TAZ"])
	var shown := ["Свой адрес", "Адрес из поручения", "0,001 TAZ"] if audience == 0 else \
		["Личность из цепи неизвестна", "Свой адрес", "0,001 TAZ"] if audience == 1 else \
		["Скрыт", "Скрыт", "Скрыта"]
	_privacy_column(columns, "Полностью shielded", shown)



func _render_public_evidence() -> void:
	_card("Публичный снимок · Zcash Testnet", "Данные ZecBlock сохранены в data/privacy_testnet.json. Экран читает статический снимок без запроса к обозревателю.")
	for kind in ["transparent", "shielded"]:
		var entry: Dictionary = public_examples[kind]
		var observed := str(entry.observed_at)
		var text := "Блок %d · %d подтверждений на %s UTC\nTXID · %s" % [
			int(entry.blockHeight), int(entry.confirmations), observed.substr(0, 16).replace("T", " "), entry.txid]
		if kind == "transparent":
			text += "\nВход · %s · %s zatoshi\nВыход · %s · %s zatoshi" % [
				entry.inputs[0].address, entry.inputs[0].value, entry.outputs[0].address, entry.outputs[0].value]
		else:
			text += "\nIronwood. Публичных входов и выходов нет. Получатель, сумма платежа и memo не раскрыты."
		_card("Testnet · прозрачный перевод" if kind == "transparent" else "Testnet · shielded-перевод", text)
		_button("PublicSource_" + kind, "Открыть источник", func(): OS.shell_open(entry.source))


func _public_snapshot_for(txid: String) -> Dictionary:
	for entry in public_examples.values():
		if entry.get("txid") == txid:
			return entry
	return {}


func _render_privacy_wallet() -> void:
	for id in ArtistCatalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status != "PAID":
			continue
		_button("PrivacyLive_" + id, "Проверить выплату · " + ArtistCatalog.ORDERS[id].title, _load_privacy_receipt.bind(id))
		if privacy_artist != id:
			continue
		_render_payout_comparison(order)
	if GameState.work.get("rewarded", false):
		_button("ReturnToWork", "Вернуться к ответу диспетчера", func(): phone.show_section("work"))


func _render_payout_comparison(order: Dictionary) -> void:
	var txid: String = order.txid
	var hash_lines := "%s\n%s" % [txid.left(32), txid.substr(32)]
	var snapshot := _public_snapshot_for(txid)
	var pair: BoxContainer = UiStyle.hbox(8) if phone.body.size.x >= 650 else UiStyle.vbox(8)
	phone.body.add_child(pair)
	if snapshot.is_empty():
		_comparison_card(pair, "Публичный снимок сети Testnet", "Публичный снимок для этого TXID отсутствует.")
	else:
		var observed := str(snapshot.observed_at).substr(0, 19).replace("T", " ")
		_comparison_card(pair, "Публичный снимок сети Testnet", "Доступно · тот же TXID\n%s\n" % hash_lines
			+ "Подтверждено · блок %d · подтверждений на снимке: %d\n" % [int(snapshot.blockHeight), int(snapshot.confirmations)]
			+ "Скрыто · адрес получателя и сумма shielded-выхода\n"
			+ "Статический снимок ZecBlock · %s UTC\ndata/privacy_testnet.json" % observed)

	var details := "Доступно · TXID\n%s" % hash_lines
	var receipt := WalletAdapter.receipt_request(order.request_id)
	var saved: bool = receipt.get("status") == "confirmed" and receipt.get("txid") == txid
	if privacy_receipt.get("txid") == txid and privacy_receipt.has("confirmations"):
		details += "\n%s · локальный RPC · подтверждений: %d" % [
			STATUS.get(privacy_receipt.status, privacy_receipt.status), privacy_receipt.confirmations]
	elif saved:
		details += "\nПодтверждено · локальный журнал · не менее %d подтверждений при зачёте. Текущая глубина недоступна." % receipt.min_confirmations
	else:
		details += "\nНедоступно · локальная проверка поступления"
	if audience == 2:
		details += "\nСкрыто в режиме наблюдателя · адрес получателя и сумма"
	elif saved:
		details += "\nДоступно · адрес получателя из журнала\n%s\nДоступно · сумма из журнала: %d zatoshi" % [
			receipt.address, receipt.amount_zat]
	_comparison_card(pair, "Shielded-кошелёк художника", details)


func _comparison_card(pair: BoxContainer, title: String, details: String) -> void:
	var card := UiStyle.quiet_panel(0.35)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_child(card)
	var stack := UiStyle.vbox(5)
	card.add_child(UiStyle.margin(stack, 4))
	stack.add_child(UiStyle.wrapped_label(title, 15, UiStyle.TEAL))
	stack.add_child(UiStyle.wrapped_label(details, 15))


func _set_audience(index: int) -> void:
	audience = index
	_redraw("privacy")


func _privacy_column(row: HBoxContainer, title: String, values: Array) -> void:
	var pane := UiStyle.quiet_panel(0.55)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.custom_minimum_size.x = 290
	row.add_child(pane)
	var stack := UiStyle.vbox(5)
	pane.add_child(UiStyle.margin(stack, 8))
	stack.add_child(UiStyle.label(title, 16, UiStyle.TEAL))
	stack.add_child(UiStyle.wrapped_label("Отправитель · %s\nПолучатель · %s\nСумма · %s\nTXID · публичный\nСтатус · включена в блок" % values, 14))


func _load_privacy_receipt(id: String) -> void:
	if busy:
		return
	busy = true
	var order := GameState.artist_order(id)
	privacy_receipt = await WalletAdapter.incoming_transaction(order.txid, GameState.ARTIST_CONFIRMATIONS)
	privacy_artist = id
	busy = false
	_redraw("privacy")


func _render_artist_orders(wallet_view: bool) -> void:
	if wallet_view:
		var eligible: Array[String] = []
		for id in ArtistCatalog.ORDERS:
			if GameState.artist_order(id).status in ["PAYMENT_PENDING", "PAID"]:
				eligible.append(id)
		if not eligible.is_empty():
			if selected_artist not in eligible:
				selected_artist = eligible[0]
				for id in eligible:
					if GameState.artist_order(id).status == "PAYMENT_PENDING":
						selected_artist = id
						break
			var options := UiStyle.hbox(5)
			phone.body.add_child(options)
			for id in eligible:
				var button := UiStyle.quiet_button(ArtistCatalog.ORDERS[id].title, 14)
				button.name = "SelectArtist_" + id
				button.disabled = id == selected_artist or busy
				button.pressed.connect(_select_artist.bind(id))
				options.add_child(button)
	for id in ArtistCatalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status == "AVAILABLE" or (wallet_view and (id != selected_artist or order.status not in ["PAYMENT_PENDING", "PAID"])):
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


func _select_artist(id: String) -> void:
	selected_artist = id
	wallet_note = ""
	_redraw("zcash")
