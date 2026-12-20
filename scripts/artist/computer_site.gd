extends VBoxContainer

signal route_requested(route: String)

const Style = preload("res://scripts/artist/computer_style.gd")
const Catalog = preload("res://scripts/artist/catalog.gd")
const Sound = preload("res://scripts/art/redesign_sound.gd")
const CLIENTS := {"mountains": "Издательство «Контур»", "city": "Студия «Сумерки»", "emotion": "Журнал «Внутри»"}
const SUMMARIES := {
	"mountains": "Обложка книги. Рассвет над долиной, горы и отражение.",
	"city": "Обложка альбома. Силуэты, тёплые окна, свет на мокрой улице.",
	"emotion": "Абстракция о тревоге. Напряжённые контуры и цветовые акценты."
}
const SECTIONS := [
	["SiteHome", "Главная", "home"], ["Orders", "Найти заказ", "orders"],
	["OrderHistory", "Мои заказы", "history"], ["ArtistMessages", "Переписки", "messages"],
	["Portfolio", "Портфолио", "portfolio"], ["ArtistPayments", "История выплат", "payments"],
	["ArtistProfile", "Профиль", "profile"]
]

var route := "home"
var busy := false
var notes: Dictionary = {}
var confirmations: Dictionary = {}
var body: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL


func show_route(next_route: String) -> void:
	route = next_route
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var header := Style.panel(Style.PAPER, Style.LINE, 0, 10)
	add_child(header)
	var top := UiStyle.hbox(12)
	header.add_child(top)
	var brand := Style.label("Obsidian Arts", 24, Style.INK)
	brand.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(brand)
	top.add_child(Style.label(StoryContent.text("Кабинет художника"), 14, Style.MUTED))
	var layout := UiStyle.hbox(0)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(layout)
	var side_panel := Style.panel(Color("e7edf5"), Style.LINE, 0, 10)
	side_panel.custom_minimum_size.x = 184
	layout.add_child(side_panel)
	var sidebar := UiStyle.vbox(5)
	side_panel.add_child(sidebar)
	for section in SECTIONS:
		var current: bool = route == section[2] or (route.begins_with("detail/") and section[2] == "orders") \
			or (route.begins_with("art/") and section[2] == "portfolio") or (route.begins_with("message/") and section[2] == "messages")
		var item := _button(sidebar, section[0], StoryContent.text(section[1]), _go.bind(section[2]), current)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not current:
			item.add_theme_stylebox_override("normal", Style.box(Color.TRANSPARENT, Color.TRANSPARENT, 5, 7))
	var content := Style.panel(Style.SURFACE, Style.LINE, 0, 14)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_child(content)
	body = UiStyle.vbox(13)
	content.add_child(Style.scroll(body))
	if route.begins_with("detail/") or route.begins_with("art/"):
		var id := route.get_slice("/", 1)
		if Catalog.ORDERS.has(id):
			_draw_detail(id)
			return
	if route.begins_with("message/") and Catalog.ORDERS.has(route.get_slice("/", 1)):
		_draw_conversation(route.get_slice("/", 1))
		return
	match route:
		"home": _draw_home()
		"orders": _draw_orders()
		"history": _draw_history()
		"messages": _draw_messages()
		"portfolio": _draw_portfolio()
		"payments": _draw_payments()
		"profile": _draw_profile()
		_: _heading(StoryContent.text("Страница недоступна"), StoryContent.text("Выберите раздел в меню."))


func _go(next_route: String) -> void:
	route_requested.emit(next_route)


func _button(parent: Control, id: String, text: String, action: Callable, accent: bool = false, mutation: bool = false) -> Button:
	var button := Style.button(text, accent)
	button.name = id
	button.disabled = mutation and busy
	button.pressed.connect(func(): Sound.play(self, "click", "UI", -22.0))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _heading(title: String, subtitle: String = "") -> void:
	body.add_child(Style.label(title, 27, Style.INK, true))
	if not subtitle.is_empty():
		body.add_child(Style.label(subtitle, 15, Style.MUTED, true))


func _card(parent: Control, fill: Color = Style.PAPER, border: Color = Style.LINE) -> VBoxContainer:
	var panel := Style.panel(fill, border, 8, 12)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := UiStyle.vbox(8)
	panel.add_child(column)
	return column


func _status(id: String) -> String:
	var order := GameState.artist_order(id)
	if order.get("payment_review", false):
		return StoryContent.text("Требуется проверка квитанции")
	if order.status == "PAYMENT_PENDING":
		var receipt := WalletAdapter.receipt_request(order.request_id)
		if not str(receipt.get("txid", "")).is_empty():
			return StoryContent.text("Ожидает подтверждений") if not confirmations.has(id) else StoryContent.text("%d / %d подтверждений при проверке") % [confirmations[id], receipt.min_confirmations]
	return StoryContent.text(Catalog.LABELS[order.status])


func _duration(id: String) -> String:
	var seconds: int = Catalog.ORDERS[id].seconds
	return StoryContent.text("Без таймера") if seconds == 0 else StoryContent.text("Срочный · %d с") % seconds


func _draw_home() -> void:
	_heading(StoryContent.text("Рабочий кабинет"), StoryContent.text("Заказы на иллюстрации от независимых клиентов."))
	var hero := _card(body, Color("e5edf8"), Color("c3d7ed"))
	var row := UiStyle.hbox(18)
	hero.add_child(row)
	var left := UiStyle.vbox(10)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	left.add_child(Style.label(StoryContent.text("Новый заказ"), 25, Style.INK, true))
	left.add_child(Style.label(StoryContent.text("Выберите бриф, закончите иллюстрацию в мастерской и сдайте её заказчику."), 16, Style.MUTED, true))
	_button(left, "FindOrders", StoryContent.text("Найти заказ"), _go.bind("orders"), true)
	var preview := Style.picture("mountains", 144)
	preview.custom_minimum_size.x = 200
	row.add_child(preview)
	var accepted := 0
	var finished := 0
	var paid := 0
	for id in Catalog.ORDERS:
		var status: String = GameState.artist_order(id).status
		if status != "AVAILABLE": accepted += 1
		if status in Catalog.FINISHED: finished += 1
		if status == "PAID": paid += 1
	var stats := UiStyle.hbox(9)
	body.add_child(stats)
	for entry in [[StoryContent.text("Мои заказы"), accepted, "history"], [StoryContent.text("Готовые работы"), finished, "portfolio"], [StoryContent.text("Выплаты"), paid, "payments"]]:
		var stat := _card(stats)
		stat.add_child(Style.label(str(entry[1]), 31, Style.BLUE))
		_button(stat, "Stat_" + entry[2], entry[0], _go.bind(entry[2]))


func _draw_orders() -> void:
	var heading := UiStyle.hbox(10)
	body.add_child(heading)
	var title := Style.label(StoryContent.text("Найти заказ"), 27)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(Style.label(StoryContent.text("3 предложения · Zcash Testnet"), 14, Style.MUTED))
	var grid := UiStyle.hbox(10)
	body.add_child(grid)
	for id in Catalog.ORDERS:
		var spec: Dictionary = Catalog.ORDERS[id]
		var card := _card(grid, Style.PAPER, Color("cba46b") if spec.seconds > 0 else Style.LINE)
		card.add_theme_constant_override("separation", 5)
		card.add_child(Style.picture(id, 96))
		card.add_child(Style.label(StoryContent.text(spec.title), 21, Style.INK, true))
		card.add_child(Style.label(StoryContent.text(CLIENTS[id]), 13, Style.MUTED, true))
		card.add_child(Style.label(Catalog.amount_text(id), 18, Style.BLUE, true))
		card.add_child(Style.label(_duration(id) + " · " + StoryContent.text(spec.level), 14, Color("93601d") if spec.seconds > 0 else Style.MUTED, true))
		card.add_child(Style.label(StoryContent.text(SUMMARIES[id]), 14, Style.INK, true))
		card.add_child(Style.label(_status(id), 14, Style.MUTED, true))
		var space := Control.new()
		space.size_flags_vertical = SIZE_EXPAND_FILL
		card.add_child(space)
		_button(card, "Order_" + id, StoryContent.text("Подробнее"), _go.bind("detail/" + id), true)


func _draw_history() -> void:
	_heading(StoryContent.text("Мои заказы"), StoryContent.text("Активные и завершённые работы"))
	var found := false
	for id in Catalog.ORDERS:
		if GameState.artist_order(id).status == "AVAILABLE":
			continue
		found = true
		var card := _card(body)
		var row := UiStyle.hbox(14)
		card.add_child(row)
		var image := Style.picture(id, 88)
		image.custom_minimum_size.x = 112
		row.add_child(image)
		var details := UiStyle.vbox(5)
		details.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(Style.label(StoryContent.text(Catalog.ORDERS[id].title), 19, Style.INK, true))
		details.add_child(Style.label(_status(id), 15, Style.MUTED, true))
		_button(details, "History_" + id, StoryContent.text("Открыть заказ"), _go.bind("detail/" + id))
	if not found:
		var empty := _card(body)
		empty.add_child(Style.label(StoryContent.text("У вас пока нет заказов."), 17))
		_button(empty, "BrowseEmpty", StoryContent.text("Перейти к каталогу"), _go.bind("orders"), true)


func _draw_messages() -> void:
	_heading(StoryContent.text("Переписки"), StoryContent.text("Ответы клиентов по отправленным иллюстрациям"))
	var found := false
	for id in Catalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status not in ["SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
			continue
		found = true
		var card := _card(body)
		card.add_child(Style.label(StoryContent.text(CLIENTS[id]) + " · " + StoryContent.text(Catalog.ORDERS[id].title), 18, Style.INK, true))
		card.add_child(Style.label(StoryContent.text("Заказчик прислал ответ.") if order.status == "SUBMITTED" else StoryContent.text("Иллюстрация подходит. Спасибо за работу."), 15, Style.MUTED, true))
		_button(card, "Message_" + id, StoryContent.text("Открыть переписку"), _go.bind("message/" + id))
	if not found:
		body.add_child(Style.label(StoryContent.text("Сообщения появятся после сдачи первого заказа."), 16, Style.MUTED, true))


func _draw_conversation(id: String) -> void:
	var order := GameState.artist_order(id)
	_heading(StoryContent.text(CLIENTS[id]), StoryContent.text(Catalog.ORDERS[id].title))
	if order.status not in ["SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
		body.add_child(Style.label(StoryContent.text("Переписка станет доступна после сдачи работы."), 16, Style.MUTED, true))
		return
	var outgoing := _card(body, Color("e5edf8"), Color("c3d7ed"))
	outgoing.add_child(Style.label(StoryContent.text("Вы · Иллюстрация отправлена"), 15, Style.BLUE))
	outgoing.add_child(Style.picture(id, 132))
	var incoming := _card(body)
	incoming.add_child(Style.label(StoryContent.text(CLIENTS[id]), 17, Style.INK, true))
	if order.status == "SUBMITTED":
		incoming.add_child(Style.label(StoryContent.text("Новое сообщение заказчика"), 15, Style.MUTED))
		_button(incoming, "ReadApproval", StoryContent.text("Прочитать ответ"), _transition_order.bind(id, "APPROVED"), true, true)
	else:
		incoming.add_child(Style.label(StoryContent.text("Иллюстрация подходит. Перевод отправлю на тестовый адрес заказа."), 16, Style.INK, true))
	if notes.has(id):
		incoming.add_child(Style.label(notes[id], 15, Style.BLUE, true))
	_button(body, "ConversationOrder", StoryContent.text("Открыть заказ"), _go.bind("detail/" + id))


func _draw_portfolio() -> void:
	_heading(StoryContent.text("Портфолио"), StoryContent.text("Завершённые иллюстрации"))
	var row := UiStyle.hbox(11)
	body.add_child(row)
	for id in Catalog.ORDERS:
		if GameState.artist_order(id).status not in Catalog.FINISHED:
			continue
		var card := _card(row)
		card.add_child(Style.picture(id, 180))
		card.add_child(Style.label(StoryContent.text(Catalog.ORDERS[id].title), 19, Style.INK, true))
		card.add_child(Style.label(_status(id), 14, Style.MUTED, true))
		_button(card, "Portfolio_" + id, StoryContent.text("Увеличить"), _go.bind("art/" + id))
	if row.get_child_count() == 0:
		body.add_child(Style.label(StoryContent.text("Первые готовые картины появятся здесь после рисования."), 16, Style.MUTED, true))


func _draw_payments() -> void:
	_heading(StoryContent.text("История выплат"), StoryContent.text("Zcash Testnet · только тестовые средства"))
	var found := false
	for id in Catalog.ORDERS:
		var state := GameState.artist_order(id)
		if state.status not in ["APPROVED", "PAYMENT_PENDING", "PAID"]:
			continue
		found = true
		var card := _card(body)
		card.add_child(Style.label(StoryContent.text(Catalog.ORDERS[id].title), 19))
		card.add_child(Style.label(Catalog.amount_text(id) + " · " + _status(id), 16, Style.BLUE, true))
		_button(card, "Payout_" + id, StoryContent.text("Подробнее о выплате"), _go.bind("detail/" + id))
	if not found:
		body.add_child(Style.label(StoryContent.text("Выплата доступна после приёмки работы."), 16, Style.MUTED, true))
	_draw_connection(body)


func _draw_profile() -> void:
	_heading(StoryContent.text("Профиль художника"))
	var profile := _card(body)
	profile.add_child(Style.label(StoryContent.text("Независимый иллюстратор"), 23))
	profile.add_child(Style.label(StoryContent.text("Обложки, пейзажи, атмосферные композиции"), 16, Style.MUTED, true))
	_button(profile, "ProfilePortfolio", StoryContent.text("Посмотреть мои работы"), _go.bind("portfolio"), true)


func _draw_detail(id: String) -> void:
	var order := GameState.artist_order(id)
	var spec: Dictionary = Catalog.ORDERS[id]
	if route.begins_with("art/") and order.status not in Catalog.FINISHED:
		_heading(StoryContent.text("Работа ещё не завершена"))
		return
	_heading(StoryContent.text(spec.title), StoryContent.text(CLIENTS[id]) + " · " + _status(id))
	var details := _card(body)
	var image := Style.picture(id, 250 if route.begins_with("art/") else 190)
	image.name = "CompletedArtwork" if order.status in Catalog.FINISHED else "OrderArtwork"
	details.add_child(image)
	var terms := UiStyle.hbox(14)
	details.add_child(terms)
	var price := Style.label(Catalog.amount_text(id), 23, Style.BLUE)
	price.size_flags_horizontal = SIZE_EXPAND_FILL
	terms.add_child(price)
	terms.add_child(Style.label(_duration(id), 15, Style.MUTED))
	details.add_child(Style.label(StoryContent.text("Бриф · ") + StoryContent.text(spec.level) + StoryContent.text(" сложность"), 16, Style.MUTED, true))
	details.add_child(Style.label(StoryContent.text(spec.brief), 16, Style.INK, true))
	details.add_child(Style.label(StoryContent.text("Оплата: защищённый платёж Zcash Testnet после приёмки."), 14, Style.MUTED, true))
	if notes.has(id):
		details.add_child(Style.label(notes[id], 15, Style.BLUE, true))
	match order.status:
		"AVAILABLE":
			_button(details, "AcceptOrder", StoryContent.text("Принять заказ"), _transition_order.bind(id, "ACCEPTED"), true, true)
		"ACCEPTED", "FAILED":
			details.add_child(Style.label(StoryContent.text("Заказ в работе. Закройте компьютер и подойдите к мольберту."), 16, Style.BLUE, true))
		"DRAWING":
			details.add_child(Style.label(StoryContent.text("Прогресс сохранён. Продолжите у мольберта."), 16, Style.BLUE, true))
		"COMPLETED":
			_button(details, "SubmitOrder", StoryContent.text("Отправить иллюстрацию"), _transition_order.bind(id, "SUBMITTED"), true, true)
		"SUBMITTED":
			details.add_child(Style.label(StoryContent.text("Заказчик прислал ответ."), 16, Style.BLUE, true))
			_button(details, "ReadApproval", StoryContent.text("Прочитать ответ"), _transition_order.bind(id, "APPROVED"), true, true)
		"APPROVED":
			details.add_child(Style.label(StoryContent.text("«Иллюстрация подходит. Перевод отправлю на тестовый адрес заказа»."), 16, Style.INK, true))
			_button(details, "IssueArtistPayment", StoryContent.text("Создать запрос Testnet"), _issue.bind(id), true, true)
			_draw_connection(details)
		"PAYMENT_PENDING", "PAID":
			_draw_payment(details, id, order)


func _draw_connection(parent: Control) -> void:
	var ready: bool = WalletAdapter.status in ["ready", "connected"]
	var text: String = StoryContent.text("Testnet подключена.") if ready else StoryContent.text("Для живой выплаты нужен локальный Testnet-кошелёк. ") + WalletAdapter.detail
	parent.add_child(Style.label(text, 14, Style.MUTED, true))


func _draw_payment(parent: Control, id: String, order: Dictionary) -> void:
	var receipt := WalletAdapter.receipt_request(order.request_id)
	var needs_review: bool = order.get("payment_review", false)
	if order.status == "PAID":
		parent.add_child(Style.label(StoryContent.text("Оплачено · не менее %d подтверждений") % GameState.artist_receipt_threshold(order), 16, Color("367359"), true))
		parent.add_child(Style.label("TXID · " + _short(str(order.txid)), 15, Style.MUTED, true))
		_button(parent, "PcCopyTxid", StoryContent.text("Копировать TXID"), func(): DisplayServer.clipboard_set(str(order.txid)))
	elif needs_review:
		parent.add_child(Style.label(StoryContent.text("Не удалось сверить прежнюю выплату. Новый запрос создавать нельзя."), 15, Style.MUTED, true))
		_button(parent, "PcCheckPayment", StoryContent.text("Проверить прежнюю выплату"), _check_payment.bind(id, ""), true, true)
	elif receipt.has("address"):
		parent.add_child(Style.label(StoryContent.text("Адрес запроса · ") + _short(receipt.address), 15, Style.INK, true))
		_button(parent, "PcCopyAddress", StoryContent.text("Копировать адрес"), func(): DisplayServer.clipboard_set(str(receipt.address)))
		_button(parent, "PcCopyRequest", StoryContent.text("Копировать заявку заказчику"), func():
			DisplayServer.clipboard_set(JSON.stringify({"request_id": order.request_id, "address": receipt.address, "amount_zat": receipt.amount_zat})))
		var input := Style.input_field(StoryContent.text("TXID или оставить пустым для поиска по адресу"))
		input.max_length = 64
		input.text = str(receipt.get("txid", ""))
		if not input.text.is_empty():
			_button(parent, "PcCopyPendingTxid", StoryContent.text("Копировать TXID"), func(): DisplayServer.clipboard_set(str(receipt.txid)))
		input.name = "PcPaymentTxid"
		parent.add_child(input)
		_button(parent, "PcCheckPayment", StoryContent.text("Проверить выплату"), func(): _check_payment(id, input.text.strip_edges()), true, true)
	else:
		parent.add_child(Style.label(StoryContent.text("Квитанция недоступна. Восстановите журнал поступлений перед проверкой."), 15, Style.MUTED, true))
	_draw_connection(parent)


func _transition_order(id: String, target: String) -> void:
	if busy:
		return
	if GameState.artist_transition(id, target):
		notes.erase(id)
		Sound.play(self, "message", "UI", -20.0)
	else:
		notes[id] = StoryContent.text("Не удалось сохранить изменение. Повторите.")
	show_route(route)


func _issue(id: String) -> void:
	if busy:
		return
	busy = true
	notes[id] = StoryContent.text("Подключение к Testnet…")
	show_route(route)
	var result := await GameState.issue_artist_payment(id)
	busy = false
	notes[id] = StoryContent.text("Запрос сохранён. Передайте заявку заказчику.") if result.has("address") else StoryContent.text("Запрос недоступен. ") + WalletAdapter.detail
	if result.has("address"):
		Sound.play(self, "message", "UI", -20.0)
	show_route(route)


func _check_payment(id: String, txid: String) -> void:
	if busy:
		return
	busy = true
	notes[id] = StoryContent.text("Проверяем поступление…")
	show_route(route)
	var result := await GameState.check_artist_payment(id, txid)
	busy = false
	var count := int(result.get("confirmations", -1))
	if count >= 0:
		confirmations[id] = count
	if result.status == "confirmed" and GameState.artist_order(id).status == "PAID":
		notes[id] = StoryContent.text("Выплата подтверждена.")
	elif result.status == "pending":
		notes[id] = StoryContent.text("Ожидается поступление.") if count < 0 else StoryContent.text("Подтверждений: %d / %d") % [count, result.min_confirmations]
	else:
		var explanations := {"wrong_amount": StoryContent.text("Сумма не совпадает с заказом."), "wrong_recipient": StoryContent.text("Адрес не совпадает с запросом."),
			"receipt_review": StoryContent.text("Проверьте прежнюю квитанцию и журнал."), "ambiguous_history": StoryContent.text("Найдено несколько поступлений. Укажите TXID."),
			"invalid_query": StoryContent.text("Требуется корректный TXID (64 символа)."), "txid_already_used": StoryContent.text("Этот перевод уже зачтён.")}
		notes[id] = explanations.get(result.get("reason"), StoryContent.text("Проверка недоступна. ") + WalletAdapter.detail)
	show_route(route)


func _short(value: String) -> String:
	return value.left(15) + "…" + value.right(10) if value.length() > 28 else value
