extends Control

signal closed
signal artwork_completed
signal world_occlusion_changed(occluded: bool)

const Catalog = preload("res://scripts/artist/catalog.gd")
const Sound = preload("res://scripts/art/redesign_sound.gd")
const ArtCanvas = preload("res://scripts/artist/canvas.gd")

var body: VBoxContainer
var shell_margin: MarginContainer
var editor: Control
var timer_label: Label
var pigment_swatch: ColorRect
var active := ""
var page := "desktop"
var note := ""
var busy := false
var fading := false
var transition: Tween
var at_easel := false
var easel_thought := ""
var header_actions: Array[Button] = []
var header_title: Label
var browser_bar: Label
var browser_frame: PanelContainer
var desktop_time: Label
var computer_hum: AudioStreamPlayer
var backdrop: ColorRect
var wash: TextureRect


func _ready() -> void:
	UiStyle.full_rect(self)
	backdrop = ColorRect.new()
	backdrop.color = Color("1b2023")
	add_child(backdrop)
	UiStyle.full_rect(backdrop)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color("263e41"), Color("191b29")])
	var surface := GradientTexture2D.new()
	surface.gradient = gradient
	surface.fill_from = Vector2(0.1, 0.0)
	surface.fill_to = Vector2(0.8, 0.95)
	wash = TextureRect.new()
	wash.texture = surface
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(wash)
	UiStyle.full_rect(wash)
	var shell := UiStyle.vbox(12)
	shell_margin = UiStyle.margin(shell, 24)
	add_child(shell_margin)
	UiStyle.full_rect(shell_margin)
	var header := UiStyle.hbox(14)
	shell.add_child(header)
	header_title = MenuStyle.label("Obsidian Arts", 27, MenuStyle.PAPER, true)
	header_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(header_title)
	desktop_time = UiStyle.label("", 17, UiStyle.TEAL)
	header.add_child(desktop_time)
	for option in [["DesktopHome", "Рабочий стол", "desktop"], ["Orders", "Заказы", "orders"], ["OrderHistory", "История", "history"], ["Portfolio", "Портфолио", "portfolio"], ["ArtistMessages", "Сообщения", "artist_messages"], ["ArtistPayments", "Выплаты", "payments"]]:
		var button := UiStyle.quiet_button(option[1], 16)
		button.name = option[0]
		button.toggle_mode = true
		button.pressed.connect(_navigate.bind(option[2]))
		header.add_child(button)
		header_actions.append(button)
	var close := UiStyle.quiet_button("Выйти  Esc", 16)
	close.name = "ExitDesktop"
	close.pressed.connect(close_desktop)
	header.add_child(close)
	shell.add_child(MenuStyle.rule())
	browser_frame = UiStyle.quiet_panel(0.84)
	shell.add_child(browser_frame)
	browser_bar = UiStyle.label("", 15, UiStyle.MUTED)
	browser_frame.add_child(UiStyle.margin(browser_bar, 5))
	body = UiStyle.vbox(9)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	shell.add_child(body)
	computer_hum = AudioStreamPlayer.new()
	computer_hum.bus = &"Ambience"
	computer_hum.stream = Sound.make("computer")
	computer_hum.volume_db = -28.0
	add_child(computer_hum)
	hide()


func open_desktop(easel: bool = false, initial_page: String = "") -> void:
	at_easel = easel
	shell_margin.add_theme_constant_override("margin_bottom", 100 if easel else 24)
	backdrop.color = Color(0.055, 0.073, 0.09, 0.69) if easel else Color("151d25")
	wash.visible = not easel
	page = initial_page if not initial_page.is_empty() else ("easel" if easel else "desktop")
	header_title.text = "Мастерская · мольберт" if easel else "Мастерская"
	note = ""
	for button in header_actions:
		button.visible = not easel
	fading = false
	show()
	_render()
	if not easel and AudioServer.get_driver_name() != "Dummy":
		computer_hum.play()
	Sound.play(self, "key")
	_fade(1.0, 0.0)
	if not easel:
		if GameState.settings.reduced_motion:
			world_occlusion_changed.emit(true)
		else:
			transition.finished.connect(func(): world_occlusion_changed.emit(true), CONNECT_ONE_SHOT)


func close_desktop() -> void:
	if fading or not visible:
		return
	world_occlusion_changed.emit(false)
	computer_hum.stop()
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
	transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	transition.tween_property(self, "modulate:a", to, 0.20)


func _flush_editor() -> void:
	if is_instance_valid(editor):
		editor.flush()
		editor.dragging = false


func _navigate(next_page: String) -> void:
	if fading:
		return
	Sound.play(self, "key", "UI", -20.0)
	_flush_editor()
	page = next_page
	note = ""
	_render()


func _button(parent: Control, id: String, title: String, callback: Callable) -> Button:
	var button := UiStyle.quiet_button(title, 16)
	button.name = id
	parent.add_child(button)
	button.pressed.connect(func(): Sound.play(self, "click"))
	button.pressed.connect(callback)
	button.disabled = busy
	return button


func _text(parent: Control, message: String, size_hint: int = 17) -> void:
	parent.add_child(UiStyle.wrapped_label(message, size_hint))


func _render() -> void:
	var section := "orders" if page == "detail" else page
	var sections := ["desktop", "orders", "history", "portfolio", "artist_messages", "payments"]
	browser_frame.visible = not at_easel and page != "desktop"
	browser_bar.text = "Obsidian Arts     /     obsidian.local/" + section
	desktop_time.visible = not at_easel
	var minutes := int(GameState.apartment_minutes)
	desktop_time.text = "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]
	for index in header_actions.size():
		header_actions[index].set_pressed_no_signal(section == sections[index])
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	editor = null
	timer_label = null
	pigment_swatch = null
	if not note.is_empty():
		_text(body, note, 15)
	match page:
		"desktop":
			_draw_home()
		"orders":
			_draw_orders()
		"history":
			_draw_history()
		"portfolio":
			_draw_portfolio()
		"artist_messages":
			_draw_messages()
		"payments":
			_draw_payments()
		"easel":
			_draw_easel()
		"detail":
			_draw_detail()
		"editor":
			_draw_editor()


func _draw_home() -> void:
	var row := UiStyle.hbox(24)
	body.add_child(row)
	var actions := UiStyle.vbox(13)
	actions.custom_minimum_size.x = 390
	actions.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(actions)
	var preview := UiStyle.quiet_panel(0.8)
	preview.custom_minimum_size.x = 510
	row.add_child(preview)
	var exhibit := UiStyle.vbox(7)
	preview.add_child(UiStyle.margin(exhibit, 12))
	var featured := "mountains"
	var current_order := ""
	var completed := 0
	var paid := 0
	for id in Catalog.ORDERS:
		var state := GameState.artist_order(id)
		if state.status in Catalog.FINISHED:
			featured = id
			completed += 1
			if state.status == "PAID":
				paid += 1
		if current_order.is_empty() and state.status not in ["AVAILABLE", "PAID"]:
			current_order = id
	_text(actions, "Мастерская художника", 35)
	_text(actions, "Возьмите бриф, выполните иллюстрацию у мольберта и отправьте её с этого компьютера.")
	if not current_order.is_empty():
		_text(actions, Catalog.ORDERS[current_order].title + " · " + Catalog.LABELS[GameState.artist_order(current_order).status], 17)
		_button(actions, "ResumeArtistOrder", "Открыть текущий заказ", _open_order.bind(current_order))
	_text(actions, "Готовых работ %d · выплат %d" % [completed, paid], 15)
	var browse := _button(actions, "BrowseOrders", "Открыть Obsidian Arts", _navigate.bind("orders"))
	browse.size_flags_horizontal = SIZE_SHRINK_BEGIN
	browse.add_theme_stylebox_override("normal", UiStyle.style_box(Color("34463f"), Color("778c7d"), 5))
	var art := ArtCanvas.new()
	art.custom_minimum_size = Vector2(480, 264)
	art.configure(featured, {}, true)
	exhibit.add_child(art)
	var caption := "Пример брифа" if completed == 0 else "Готовая иллюстрация"
	exhibit.add_child(UiStyle.label(caption + " · " + Catalog.ORDERS[featured].title, 15, UiStyle.TEAL))


func _draw_orders() -> void:
	_text(body, "Заказы", 28)
	var row := UiStyle.hbox(14)
	body.add_child(row)
	for id in Catalog.ORDERS:
		var spec: Dictionary = Catalog.ORDERS[id]
		var panel := UiStyle.quiet_panel(0.92)
		var card_style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		card_style.bg_color = UiStyle.PANEL
		card_style.border_color = UiStyle.AMBER if spec.seconds > 0 else Color("4d5653")
		card_style.border_width_top = 2
		panel.add_theme_stylebox_override("panel", card_style)
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(panel)
		var column := UiStyle.vbox(8)
		panel.add_child(UiStyle.margin(column, 12))
		var thumbnail := ArtCanvas.new()
		thumbnail.custom_minimum_size.y = 188
		thumbnail.configure(id, {}, true)
		column.add_child(thumbnail)
		_text(column, spec.title, 24)
		var terms := UiStyle.hbox(9)
		column.add_child(terms)
		var price := UiStyle.label(Catalog.amount_text(id), 19, UiStyle.PAPER)
		price.size_flags_horizontal = SIZE_EXPAND_FILL
		terms.add_child(price)
		var duration := "Без таймера" if spec.seconds == 0 else "%d с" % spec.seconds
		terms.add_child(UiStyle.label(duration, 16, UiStyle.AMBER if spec.seconds > 0 else UiStyle.MUTED))
		_text(column, spec.brief, 16)
		_text(column, spec.level, 16)
		var status: String = GameState.artist_order(id).status
		var ink := UiStyle.SUCCESS if status == "PAID" else UiStyle.MUTED
		if status in ["FAILED", "PAYMENT_PENDING"]:
			ink = UiStyle.DANGER.lightened(0.47) if status == "FAILED" else UiStyle.AMBER
		column.add_child(UiStyle.wrapped_label(Catalog.LABELS[status], 16, ink))
		var filler := Control.new()
		filler.size_flags_vertical = SIZE_EXPAND_FILL
		column.add_child(filler)
		var buttons := UiStyle.hbox(8)
		column.add_child(buttons)
		var detail := _button(buttons, "Order_" + id, "Бриф", _open_order.bind(id))
		detail.size_flags_horizontal = SIZE_EXPAND_FILL
		if status == "AVAILABLE":
			_button(buttons, "Accept_" + id, "Принять", _accept_card.bind(id))


func _accept_card(id: String) -> void:
	active = id
	_change("ACCEPTED")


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
		if GameState.artist_order(id).status not in Catalog.FINISHED:
			continue
		var entry := UiStyle.vbox(8)
		entry.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(entry)
		var image := ArtCanvas.new()
		image.custom_minimum_size.y = 176
		image.configure(id, {}, true)
		entry.add_child(image)
		_text(entry, Catalog.LABELS[GameState.artist_order(id).status], 15)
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


func _draw_payments() -> void:
	_text(body, "Выплаты · Zcash Testnet", 27)
	var found := false
	for id in Catalog.ORDERS:
		var state := GameState.artist_order(id)
		if state.status in ["APPROVED", "PAYMENT_PENDING", "PAID"]:
			found = true
			_button(body, "Payout_" + id, "%s · %s · %s" % [
				Catalog.ORDERS[id].title, Catalog.amount_text(id), Catalog.LABELS[state.status]], _open_order.bind(id))
	if not found:
		_text(body, "Выплата становится доступна после приёмки работы заказчиком.")


func _draw_detail() -> void:
	var order := GameState.artist_order(active)
	var spec: Dictionary = Catalog.ORDERS[active]
	_text(body, spec.title + " · " + Catalog.LABELS[order.status], 27)
	_text(body, spec.brief + "  " + Catalog.amount_text(active))
	if order.status in Catalog.FINISHED:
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
			if order.get("payment_review", false):
				_text(body, "Подтверждение прежней выплаты недоступно. Откройте Zcash в телефоне, чтобы проверить квитанцию.")
			else:
				_text(body, "Адрес создан. Откройте телефон, чтобы скопировать его и проверить выплату.")
		"PAID":
			_text(body, "Выплата подтверждена · " + str(order.txid), 14)


func _change(target: String) -> void:
	if not GameState.artist_transition(active, target):
		note = "Не удалось сохранить изменение. Повторите."
		_render()
	else:
		if target == "SUBMITTED":
			Sound.play(self, "message")
		_navigate("editor" if target == "DRAWING" else "detail")


func _draw_editor() -> void:
	var order := GameState.artist_order(active)
	var spec: Dictionary = Catalog.ORDERS[active]
	var heading := UiStyle.hbox(14)
	body.add_child(heading)
	var title := MenuStyle.label(spec.title, 32, UiStyle.PAPER, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	timer_label = UiStyle.label("", 18, UiStyle.PAPER)
	timer_label.name = "DrawingProgress"
	heading.add_child(timer_label)

	var workspace := UiStyle.hbox(18)
	workspace.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(workspace)
	editor = ArtCanvas.new()
	editor.name = "DrawingCanvas"
	editor.size_flags_horizontal = SIZE_EXPAND_FILL
	editor.custom_minimum_size.y = 250
	workspace.add_child(editor)

	var rail := UiStyle.scene_panel()
	rail.custom_minimum_size.x = 274
	workspace.add_child(rail)
	workspace.move_child(rail, 0)
	var notes_column := UiStyle.vbox(8)
	rail.add_child(UiStyle.margin(notes_column, 12))
	var notes_scroll := ScrollContainer.new()
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notes_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	notes_column.add_child(notes_scroll)
	var notes := UiStyle.vbox(9)
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	notes_scroll.add_child(notes)
	notes.add_child(UiStyle.label("Бриф", 23, UiStyle.AMBER))
	_text(notes, spec.brief, 18)
	notes.add_child(MenuStyle.rule())
	var brush := UiStyle.hbox(12)
	notes.add_child(brush)
	brush.add_child(UiStyle.label("Кисть", 21, UiStyle.PAPER))
	pigment_swatch = ColorRect.new()
	pigment_swatch.custom_minimum_size = Vector2(26, 14)
	pigment_swatch.size_flags_vertical = SIZE_SHRINK_CENTER
	pigment_swatch.mouse_filter = MOUSE_FILTER_IGNORE
	pigment_swatch.tooltip_text = "Цвет текущего мазка"
	brush.add_child(pigment_swatch)
	var instructions := UiStyle.wrapped_label("Удерживайте ЛКМ и ведите кисть к светлому кольцу. Между группами отпускайте кнопку.", 16)
	instructions.visible = int(order.group) == 0
	notes.add_child(instructions)
	editor.checkpoint.connect(func(group: int, _point: int, _seconds: float, _started: bool):
		instructions.visible = group == 0)
	var feedback := UiStyle.wrapped_label("Esc — вернуться к мольберту.", 16, UiStyle.MUTED)
	feedback.custom_minimum_size.y = 42
	notes.add_child(feedback)
	editor.brush_feedback.connect(func(off_route: bool):
		feedback.text = "Вернитесь к последней точке контура." if off_route else "Esc — вернуться к мольберту."
		feedback.add_theme_color_override("font_color", UiStyle.AMBER if off_route else UiStyle.MUTED))
	if not easel_thought.is_empty():
		notes_column.add_child(MenuStyle.rule())
		var thought := UiStyle.vbox(4)
		thought.name = "EaselThought"
		notes_column.add_child(thought)
		thought.add_child(MenuStyle.label("Мысли", 18, UiStyle.AMBER, true))
		thought.add_child(UiStyle.wrapped_label(easel_thought, 15, UiStyle.PAPER))
		var portrait := TextureRect.new()
		portrait.name = "EaselPortrait"
		portrait.texture = preload("res://assets/art/redesign/hero_portrait.png")
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size.y = 86
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		thought.add_child(portrait)
	editor.configure(active, order, false)
	editor.checkpoint.connect(_checkpoint)
	editor.clock_changed.connect(_clock)
	_clock(editor.seconds, editor.started)


func _clock(seconds: float, started: bool) -> void:
	if not is_instance_valid(timer_label):
		return
	var pigments: Array = ArtCanvas.PALETTES[active]
	pigment_swatch.color = Color(pigments[mini(editor.group, pigments.size() - 1)])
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
			Sound.play(self, "finish", "UI", -13.0)
			artwork_completed.emit()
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
