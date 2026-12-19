extends Control

signal closed

const Catalog = preload("res://scripts/artist/catalog.gd")
const ArtCanvas = preload("res://scripts/artist/canvas.gd")

var body: VBoxContainer
var editor: Control
var timer_label: Label
var active := ""
var page := "desktop"
var note := ""
var busy := false
var fading := false
var transition: Tween
var at_easel := false
var header_actions: Array[Button] = []


func _ready() -> void:
	UiStyle.full_rect(self)
	var backdrop := ColorRect.new()
	backdrop.color = Color("171a20")
	add_child(backdrop)
	UiStyle.full_rect(backdrop)
	var shell := UiStyle.vbox(12)
	var margin := UiStyle.margin(shell, 24)
	add_child(margin)
	UiStyle.full_rect(margin)
	var header := UiStyle.hbox(14)
	shell.add_child(header)
	var title := MenuStyle.label("Obsidian Arts · мастерская", 27, MenuStyle.PAPER, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	for option in [["DesktopHome", "Рабочий стол", "desktop"], ["Orders", "Заказы", "orders"], ["OrderHistory", "История", "history"], ["Portfolio", "Портфолио", "portfolio"], ["ArtistMessages", "Сообщения", "artist_messages"]]:
		var button := UiStyle.quiet_button(option[1], 16)
		button.name = option[0]
		button.pressed.connect(_navigate.bind(option[2]))
		header.add_child(button)
		header_actions.append(button)
	var close := UiStyle.quiet_button("Выйти  Esc", 16)
	close.name = "ExitDesktop"
	close.pressed.connect(close_desktop)
	header.add_child(close)
	shell.add_child(MenuStyle.rule())
	body = UiStyle.vbox(9)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	shell.add_child(body)
	hide()


func open_desktop(easel: bool = false) -> void:
	at_easel = easel
	page = "easel" if easel else "desktop"
	note = ""
	for button in header_actions:
		button.visible = not easel
	fading = false
	show()
	_render()
	_fade(1.0, 0.0)


func close_desktop() -> void:
	if fading or not visible:
		return
	_flush_editor()
	if is_instance_valid(editor):
		editor.set_process(false)
		editor.mouse_filter = MOUSE_FILTER_IGNORE
	if GameState.settings.reduced_motion:
		hide()
		closed.emit()
		return
	fading = true
	_fade(0.0, modulate.a)
	transition.finished.connect(func(): hide(); fading = false; closed.emit(), CONNECT_ONE_SHOT)


func _fade(to: float, from: float) -> void:
	if transition:
		transition.kill()
	modulate.a = from
	if GameState.settings.reduced_motion:
		modulate.a = to
		return
	transition = create_tween()
	transition.tween_property(self, "modulate:a", to, 0.20)


func _flush_editor() -> void:
	if is_instance_valid(editor):
		editor.flush()
		editor.dragging = false


func _navigate(next_page: String) -> void:
	if fading:
		return
	_flush_editor()
	page = next_page
	note = ""
	_render()


func _button(parent: Control, id: String, title: String, callback: Callable) -> Button:
	var button := UiStyle.quiet_button(title, 16)
	button.name = id
	parent.add_child(button)
	button.pressed.connect(callback)
	button.disabled = busy
	return button


func _text(parent: Control, message: String, size_hint: int = 17) -> void:
	parent.add_child(UiStyle.wrapped_label(message, size_hint))


func _render() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	editor = null
	timer_label = null
	if not note.is_empty():
		_text(body, note, 15)
	match page:
		"desktop":
			_text(body, "Мастерская художника", 34)
			_text(body, "Obsidian Arts прислала новые брифы. Откройте заказ, проведите кистью по ориентирам и отправьте иллюстрацию на проверку.")
			var paid := 0
			for id in Catalog.ORDERS:
				if GameState.artist_order(id).status == "PAID":
					paid += 1
			_text(body, "Уведомления · оплачено заказов %d из %d" % [paid, Catalog.ORDERS.size()])
			_button(body, "BrowseOrders", "Открыть Obsidian Arts", _navigate.bind("orders"))
		"orders":
			_draw_orders()
		"history":
			_draw_history()
		"portfolio":
			_draw_portfolio()
		"artist_messages":
			_draw_messages()
		"easel":
			_draw_easel()
		"detail":
			_draw_detail()
		"editor":
			_draw_editor()


func _draw_orders() -> void:
	_text(body, "Доступные брифы", 25)
	var row := UiStyle.hbox(14)
	body.add_child(row)
	for id in Catalog.ORDERS:
		var spec: Dictionary = Catalog.ORDERS[id]
		var panel := UiStyle.quiet_panel(0.75)
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(panel)
		var column := UiStyle.vbox(8)
		panel.add_child(UiStyle.margin(column, 12))
		var thumbnail := ArtCanvas.new()
		thumbnail.custom_minimum_size.y = 145
		thumbnail.configure(id, {}, true)
		column.add_child(thumbnail)
		_text(column, spec.title, 23)
		_text(column, spec.brief, 15)
		var duration := "Без таймера" if spec.seconds == 0 else "%d с" % spec.seconds
		_text(column, "%s · %s · %s" % [spec.level, duration, Catalog.amount_text(id)], 15)
		_text(column, Catalog.LABELS[GameState.artist_order(id).status], 15)
		_button(column, "Order_" + id, "Открыть бриф", _open_order.bind(id))


func _draw_history() -> void:
	_text(body, "История заказов", 25)
	for id in Catalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status == "AVAILABLE":
			continue
		_button(body, "History_" + id, Catalog.ORDERS[id].title + " · " + Catalog.LABELS[order.status],
			_open_order.bind(id))
	if GameState.artist_orders.is_empty():
		_text(body, "Принятые заказы появятся здесь.")


func _open_order(id: String) -> void:
	active = id
	_navigate("detail")


func _draw_easel() -> void:
	_text(body, "Мольберт", 30)
	var found := false
	for id in Catalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status not in ["ACCEPTED", "DRAWING", "FAILED"]:
			continue
		found = true
		var label: String = {"ACCEPTED": "Начать работу", "DRAWING": "Продолжить", "FAILED": "Время вышло · повторить"}[order.status]
		_button(body, "Paint_" + id, label + " · " + Catalog.ORDERS[id].title, _paint.bind(id, order.status))
	if not found:
		_text(body, "Возьмите бриф на компьютере. Готовую работу можно отправить там же.")


func _paint(id: String, status: String) -> void:
	if not at_easel:
		return
	active = id
	if status == "DRAWING":
		_navigate("editor")
	else:
		_change("DRAWING")


func _draw_portfolio() -> void:
	_text(body, "Портфолио · готовые работы", 25)
	var row := UiStyle.hbox(12)
	body.add_child(row)
	for id in Catalog.ORDERS:
		if GameState.artist_order(id).status not in ["COMPLETED", "SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
			continue
		var entry := UiStyle.vbox(8)
		entry.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(entry)
		var image := ArtCanvas.new()
		image.custom_minimum_size.y = 176
		image.configure(id, {}, true)
		entry.add_child(image)
		_button(entry, "Portfolio_" + id, Catalog.ORDERS[id].title, _open_order.bind(id))
	if row.get_child_count() == 0:
		_text(body, "Завершённые иллюстрации появятся здесь.")


func _draw_messages() -> void:
	_text(body, "Сообщения заказчиков", 25)
	var found := false
	for id in Catalog.ORDERS:
		var state := GameState.artist_order(id)
		if state.status in ["SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
			found = true
			_button(body, "Message_" + id, Catalog.ORDERS[id].title + " · " + Catalog.LABELS[state.status],
				_open_order.bind(id))
	if not found:
		_text(body, "Ответы появятся после сдачи работ.")


func _draw_detail() -> void:
	var order := GameState.artist_order(active)
	var spec: Dictionary = Catalog.ORDERS[active]
	_text(body, spec.title + " · " + Catalog.LABELS[order.status], 27)
	_text(body, spec.brief + "  " + Catalog.amount_text(active))
	if order.status in ["COMPLETED", "SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
		var artwork := ArtCanvas.new()
		artwork.name = "CompletedArtwork"
		artwork.custom_minimum_size.y = 195
		artwork.size_flags_vertical = SIZE_EXPAND_FILL
		artwork.configure(active, {}, true)
		body.add_child(artwork)
	match order.status:
		"AVAILABLE":
			_button(body, "AcceptOrder", "Принять заказ", _change.bind("ACCEPTED"))
		"ACCEPTED", "FAILED":
			_text(body, "Встаньте из-за компьютера и подойдите к мольберту, чтобы рисовать.")
		"DRAWING":
			_text(body, "Прогресс сохранён. Продолжите работу у мольберта.")
		"COMPLETED":
			_button(body, "SubmitOrder", "Отправить иллюстрацию", _change.bind("SUBMITTED"))
		"SUBMITTED":
			_text(body, "Уведомление · заказчик прислал ответ.")
			_button(body, "ReadApproval", "Прочитать ответ", _change.bind("APPROVED"))
		"APPROVED":
			_text(body, "«Иллюстрация подходит. Перевод отправлю на тестовый адрес заказа».")
			_button(body, "IssueArtistPayment", "Создать запрос Testnet", _issue)
		"PAYMENT_PENDING":
			_text(body, "Адрес создан. Откройте телефон, чтобы скопировать его и проверить выплату.")
		"PAID":
			_text(body, "Выплата подтверждена · " + str(order.txid), 14)


func _change(target: String) -> void:
	if not GameState.artist_transition(active, target):
		note = "Не удалось сохранить изменение. Повторите."
		_render()
	else:
		_navigate("editor" if target == "DRAWING" else "detail")


func _draw_editor() -> void:
	var order := GameState.artist_order(active)
	_text(body, Catalog.ORDERS[active].title + " · редактор", 25)
	_text(body, "Начните на светлом кольце. Удерживайте ЛКМ и ведите кисть по контуру. Между группами отпустите ЛКМ.", 15)
	timer_label = UiStyle.label("", 17, UiStyle.PAPER)
	timer_label.name = "DrawingProgress"
	body.add_child(timer_label)
	editor = ArtCanvas.new()
	editor.name = "DrawingCanvas"
	editor.size_flags_vertical = SIZE_EXPAND_FILL
	editor.custom_minimum_size.y = 250
	body.add_child(editor)
	editor.configure(active, order, false)
	editor.checkpoint.connect(_checkpoint)
	editor.clock_changed.connect(_clock)
	_clock(editor.seconds, editor.started)


func _clock(seconds: float, started: bool) -> void:
	if not is_instance_valid(timer_label):
		return
	var limit: int = Catalog.ORDERS[active].seconds
	var time := "без таймера" if limit == 0 else "%d с%s" % [ceili(seconds), "" if started else " · до первого мазка"]
	timer_label.text = "%d%% · Группы %d / %d · %s" % [editor.percent(), editor.group, Catalog.PATHS[active].size(), time]
	timer_label.add_theme_color_override("font_color", UiStyle.AMBER if limit > 0 and seconds <= 10 else UiStyle.PAPER)


func _checkpoint(group: int, point: int, seconds: float, started: bool) -> void:
	if GameState.artist_order(active).status != "DRAWING":
		return
	if not GameState.artist_checkpoint(active, group, point, seconds, started):
		note = "Не удалось сохранить рисунок."
		_show_result.call_deferred(active)
		return
	_clock(seconds, started)
	var status := str(GameState.artist_order(active).status)
	if status == "COMPLETED":
		if not GameState.settings.reduced_motion:
			var animation := create_tween()
			animation.tween_property(editor, "modulate:a", 0.35, 0.25)
			animation.finished.connect(_show_result.bind(active), CONNECT_ONE_SHOT)
		else:
			_show_result.call_deferred(active)
	elif status == "FAILED":
		_show_result.call_deferred(active)


func _show_result(id: String) -> void:
	if active == id and page == "editor":
		if GameState.artist_order(id).status == "COMPLETED":
			close_desktop()
		else:
			page = "easel"
			_render()


func _issue() -> void:
	if busy:
		return
	busy = true
	_render()
	var id := active
	var result := await GameState.issue_artist_payment(id)
	busy = false
	note = "Запрос сохранён." if result.has("address") else "Запрос недоступен. " + WalletAdapter.detail
	if active == id and page == "detail":
		_render()
