extends RefCounted

const ArtistCatalog = preload("res://scripts/artist/catalog.gd")
const AUDIENCES := ["Владелец", "Участник", "Наблюдатель"]
const STATUS := {"pending": "Ожидание", "confirmed": "Подтверждено",
	"failed": "Отклонено", "unavailable": "Недоступно"}

var phone: Control
var busy := false
var wallet_note := ""
var history: Dictionary = {}
var audience := 0
var selected_artist := ""
var privacy_artist := ""
var show_public_snapshot := false
var public_examples := StoryContent.read_dictionary("res://data/privacy_testnet.json")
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
	if GameState.artist_orders.is_empty():
		_card("Нет принятых заказов", "Откройте Obsidian Arts на компьютере в кабинете, чтобы найти первый заказ.")
	_render_artist_orders(false)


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
	if history.get("status") == "available":
		if history.receipts.is_empty():
			_card("История LIVE TESTNET", "Входящих операций пока нет.")
		for receipt in history.receipts:
			var amount: int = receipt.amount_zat
			_card("Входящее · %s · %s" % [receipt.pool, STATUS.get(receipt.status, receipt.status)],
				"%d zatoshi · %d подтверждений\n%s" % [amount, receipt.confirmations, receipt.txid])
	elif not history.is_empty():
		_card("История LIVE TESTNET", "Недоступна. Обновите после подключения и синхронизации.")


func _load_history() -> void:
	if busy:
		return
	busy = true
	history = await WalletAdapter.incoming_transactions(10)
	busy = false
	_redraw("zcash")


func _artist_check_note(id: String, result: Dictionary) -> String:
	match result.get("reason", ""):
		"wrong_amount": return "Сумма не совпадает. Ожидается " + ArtistCatalog.amount_text(id)
		"wrong_recipient": return "Этот TXID относится к другому получателю. Сверьте адрес заказа с оператором."
		"connection": return "Локальный RPC недоступен. Оператору нужно проверить запуск и синхронизацию zecd."
		"rpc_interrupted": return "Связь с локальным RPC оборвалась во время проверки. Подключитесь и проверьте тот же TXID."
		"request_conflict", "duplicate_address": return "Повторная заявка отклонена. Используйте исходную заявку и сверяйте прежнюю выплату."
		"receipt_review": return "Не удалось сверить квитанцию с заказом. Проверьте прежний журнал и TXID."
		"ambiguous_history": return "Найдено несколько поступлений. Укажите TXID из квитанции заказчика."
		"unknown_txid": return "Кошелёк ещё не видит этот TXID. Проверьте его и повторите позже."
		"invalid_query", "awaiting_txid": return "Введите TXID из 64 шестнадцатеричных символов."
		"txid_already_used": return "Этот перевод уже зачтён."
		"storage", "storage_lock": return "Журнал недоступен. Повторите после восстановления записи."
		"busy": return "Идёт обновление. Повторите позже."
	if result.status == "unavailable":
		return "Данные недоступны. Проверьте локальный RPC и синхронизацию. " + WalletAdapter.detail
	if result.status == "confirmed":
		return "Выплата получена." if GameState.artist_order(id).status == "PAID" else "Запись не сохранена. Обновите выплату."
	if result.status == "pending" and result.has("confirmations"):
		return "Ожидание · %d / %d подтверждений" % [result.confirmations,
			result.get("min_confirmations", GameState.ARTIST_CONFIRMATIONS)]
	return STATUS.get(result.status, result.status)


func render_privacy() -> void:
	if audience == 2 and show_public_snapshot:
		_card("Privacy Monitor · публичный Testnet", "Две подтверждённые операции из открытого обозревателя.")
	else:
		_card("Privacy Monitor · учебное сравнение", "Иллюстрация, не данные. Условные адреса и суммы для разных участников.")
	var roles := UiStyle.hbox(8)
	phone.body.add_child(roles)
	for index in AUDIENCES.size():
		var role := UiStyle.quiet_button(AUDIENCES[index], 15)
		role.name = "PrivacyRole" + str(index)
		role.disabled = index == audience
		role.pressed.connect(_set_audience.bind(index))
		roles.add_child(role)
	# Keep the original keyboard/test affordance as a separate next-role control.
	var next := UiStyle.quiet_button("Режим отображения: следующая роль", 14)
	next.name = "ToggleObserver"
	next.pressed.connect(func(): _set_audience((audience + 1) % AUDIENCES.size()))
	phone.body.add_child(next)
	if audience == 2 and not public_examples.is_empty():
		_button("TogglePublicEvidence", "Учебная модель" if show_public_snapshot else "Публичные данные Testnet",
			func(): show_public_snapshot = not show_public_snapshot; _redraw("privacy"))
	_render_privacy_wallet()
	if audience == 2 and show_public_snapshot and not public_examples.is_empty():
		_render_public_evidence()
	else:
		_render_privacy_model()
	_card("Что может раскрыть связь", "IP, выписка или переписка. В смешанном переводе видны прозрачные входы и выходы. Публичный TXID позволяет отследить включение в блок.")


func _render_privacy_model() -> void:
	var columns := UiStyle.hbox(10)
	phone.body.add_child(columns)
	_privacy_column(columns, "Полностью прозрачная",
		["Публичный адрес A", "Публичный адрес B", "0,001 TAZ"])
	var shown := ["Свой адрес", "Адрес из поручения", "0,001 TAZ"] if audience == 0 else \
		["Личность из цепи неизвестна", "Свой адрес", "0,001 TAZ"] if audience == 1 else \
		["Скрыт", "Скрыт", "Скрыта"]
	_privacy_column(columns, "Полностью shielded", shown)



func _render_public_evidence() -> void:
	_card("Публичный снимок · Zcash Testnet", "Источник ZecBlock REST. Только открытые данные, без viewing key и доступа к кошельку.")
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


func _render_privacy_wallet() -> void:
	for id in ArtistCatalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status not in ["PAID", "PAYMENT_PENDING"]:
			continue
		var receipt := WalletAdapter.receipt_request(order.request_id)
		if receipt.get("txid", "").is_empty() or order.get("payment_review", false):
			continue
		_button("PrivacyLive_" + id, "Сравнить TXID · " + ArtistCatalog.ORDERS[id].title, _load_privacy_receipt.bind(id))
		if privacy_artist != id:
			continue
		_render_txid_comparison(receipt)


func _snapshot_for(txid: String) -> Dictionary:
	for snapshot in public_examples.values():
		if snapshot.get("txid", "") == txid:
			return snapshot
	return {}


func _render_txid_comparison(receipt: Dictionary) -> void:
	var txid: String = receipt.txid
	_card("Сравнение по одному TXID", txid)
	var columns := UiStyle.hbox(8)
	phone.body.add_child(columns)
	columns.name = "ReceiptComparison"
	var wallet_fields := PackedStringArray()
	var fresh: bool = privacy_receipt.get("txid") == txid and privacy_receipt.has("outputs")
	var depth: Variant = privacy_receipt.get("confirmations") if fresh else receipt.get("confirmations")
	var depth_source := "локальный RPC" if fresh else "журнал квитанций"
	if depth == null:
		wallet_fields.append("Глубина · нет сохранённого измерения [журнал квитанций]")
	else:
		wallet_fields.append("Глубина · %s [%s]" % [depth, depth_source])
	if audience == 2:
		wallet_fields.append("Адрес и сумма скрыты этим режимом отображения.")
	else:
		var matched := 0
		if fresh:
			for output in privacy_receipt.outputs:
				if output.shielded and output.address == receipt.address:
					if output.amount_zat > receipt.amount_zat - matched:
						matched = -1
						break
					matched += output.amount_zat
		if matched == receipt.amount_zat:
			wallet_fields.append("Адрес · %s [локальный RPC]" % receipt.address)
			wallet_fields.append("Сумма · %d zatoshi [локальный RPC]" % matched)
		else:
			wallet_fields.append("Адрес · %s [журнал квитанций]" % receipt.address)
			wallet_fields.append("Сверенная сумма · %d zatoshi [журнал квитанций]" % receipt.amount_zat)
	_comparison_column(columns, "Кошелёк", "\n".join(wallet_fields), "WalletComparison")
	var snapshot := _snapshot_for(txid)
	var public_text := "Публичного снимка для этого TXID нет."
	if not snapshot.is_empty():
		public_text = "Дата · %s [снимок]\nБлок · %s [снимок]\nГлубина · %d [на дату снимка]" % [
			snapshot.observed_at, snapshot.blockHeight, int(snapshot.confirmations)]
		if snapshot.outputs.is_empty():
			public_text += "\nАдрес и сумма · нет в публичных выходах [снимок]"
		else:
			for output in snapshot.outputs:
				public_text += "\nАдрес · %s [снимок]\nСумма · %s zatoshi [снимок]" % [output.address, output.value]
	_comparison_column(columns, "Публика", public_text, "PublicComparison")


func _comparison_column(row: HBoxContainer, title: String, description: String, id: String) -> void:
	var pane := UiStyle.quiet_panel(0.55)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pane)
	var stack := UiStyle.vbox(5)
	pane.add_child(UiStyle.margin(stack, 8))
	stack.add_child(UiStyle.wrapped_label(title, 16, UiStyle.TEAL))
	var details := UiStyle.wrapped_label(description, 14)
	details.name = id
	stack.add_child(details)


func _set_audience(index: int) -> void:
	audience = index
	_redraw("privacy")


func _privacy_column(row: HBoxContainer, title: String, values: Array) -> void:
	var pane := UiStyle.quiet_panel(0.55)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.custom_minimum_size.x = 0
	row.add_child(pane)
	var stack := UiStyle.vbox(5)
	pane.add_child(UiStyle.margin(stack, 8))
	stack.add_child(UiStyle.wrapped_label(title, 16, UiStyle.TEAL))
	stack.add_child(UiStyle.wrapped_label("Отправитель · %s\nПолучатель · %s\nСумма · %s\nTXID · публичный\nСтатус · включена в блок" % values, 14))


func _load_privacy_receipt(id: String) -> void:
	if busy:
		return
	busy = true
	var order := GameState.artist_order(id)
	var receipt := WalletAdapter.receipt_request(order.request_id)
	privacy_receipt = await WalletAdapter.incoming_transaction(receipt.txid, int(receipt.min_confirmations))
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
			var options := UiStyle.vbox(5)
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
		var needs_review: bool = order.get("payment_review", false)
		if needs_review:
			description += "\nВыплата требует проверки. Восстановите прежнюю квитанцию и проверьте поступление. Повторно отправлять средства не нужно."
		elif wallet_view and receipt.has("address"):
			var depth := str(receipt.confirmations) if receipt.has("confirmations") else "—"
			if depth == "—" and order.status == "PAID":
				depth = "≥%d" % int(receipt.min_confirmations)
			description += "\nАдрес заказа · %s\nПоследний сверенный TXID · %s\nПодтверждения при проверке · %s / %d" % [
				receipt.address, receipt.txid if not receipt.txid.is_empty() else "ожидается", depth, receipt.min_confirmations]
			if order.status == "PAID":
				description += "\nИгрок · квитанция сохранена.\nОператор · выплата завершена."
			elif receipt.txid.is_empty():
				description += "\nИгрок · передайте заявку оператору.\nОператор · сверьте историю, выполните одну выплату и передайте TXID."
			else:
				description += "\nИгрок · подождите и проверьте тот же TXID.\nОператор · дождитесь подтверждений этой выплаты."
		elif order.status == "PAID":
			description += "\nВыплата получена · " + _short(order.txid)
		elif order.status == "APPROVED":
			description += "\nИгрок · создайте запрос на компьютере.\nОператор · дождитесь заявки с адресом и суммой."
		_card("Obsidian Arts · " + title, description)
		if wallet_view and order.status == "PAID":
			_button("CopyTxid_" + id, "Копировать TXID", func(): DisplayServer.clipboard_set(order.txid))
		if wallet_view and needs_review:
			_button("CheckArtist_" + id, "Проверить прежнюю выплату", func(): _check_artist(id, ""))
		elif wallet_view and order.status == "PAYMENT_PENDING" and receipt.has("address"):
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
	wallet_note = _artist_check_note(id, result)
	_redraw("zcash")


func _short(value: String) -> String:
	return value.left(13) + "…" + value.right(9) if value.length() > 25 else value


func _select_artist(id: String) -> void:
	selected_artist = id
	wallet_note = ""
	_redraw("zcash")
