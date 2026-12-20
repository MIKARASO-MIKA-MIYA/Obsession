extends Control

signal close_requested
signal payment_received
const Sound = preload("res://scripts/art/redesign_sound.gd")
const WorkApps = preload("res://scripts/phone/phone_work_apps.gd")
var apps: RefCounted
var phone_data: Dictionary
var body: VBoxContainer
var scroll: ScrollContainer
var section := "home"
var balance_label: Label
var status_label: Label
var refresh_button: Button
const APPS := [
	["messages", "Сообщения", "message"], ["contacts", "Контакты", "person"],
	["calls", "Звонки", "call"], ["finance", "Финансы", "finance"],
	["zcash", "Zcash", "cash"], ["work", "Obsidian Arts", "work"],
	["privacy", "Приватность", "lock"],
]
var tiles: GridContainer
var app_title: Label
var time_label: Label
var home_button: Button
var handset: PanelContainer
var _entrance: Tween
var _notification_sound: AudioStreamPlayer
var _paid_orders: Dictionary = {}
var _observing_payments := false


func _ready() -> void:
	UiStyle.full_rect(self)
	apps = WorkApps.new(self)
	phone_data = StoryContent.read_dictionary("res://data/phone.json")
	var dimmer := UiStyle.screen_dimmer(0.39)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var dock := HBoxContainer.new()
	dock.alignment = BoxContainer.ALIGNMENT_END
	add_child(dock)
	UiStyle.full_rect(dock)
	dock.offset_right = -32
	handset = UiStyle.quiet_panel()
	handset.custom_minimum_size = Vector2(436, 618)
	handset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock.add_child(handset)
	var frame := handset.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	frame.bg_color = Color("121e20")
	frame.border_color = Color("59655e")
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(27)
	frame.shadow_color = Color(0.02, 0.03, 0.03, 0.65)
	frame.shadow_size = 18
	handset.add_theme_stylebox_override("panel", frame)
	var content := UiStyle.vbox(11)
	handset.add_child(UiStyle.margin(content, 17))
	var status := UiStyle.hbox(10)
	content.add_child(status)
	time_label = UiStyle.label("", 16, UiStyle.PAPER)
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(time_label)
	var close := UiStyle.quiet_button(StoryContent.text("Закрыть · P"), 14)
	close.pressed.connect(func(): close_requested.emit())
	status.add_child(close)
	content.add_child(MenuStyle.rule())
	app_title = MenuStyle.label("", 30, MenuStyle.PAPER, true)
	content.add_child(app_title)
	tiles = GridContainer.new()
	tiles.columns = 3
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 9)
	content.add_child(tiles)
	for entry in APPS:
		var tile := UiStyle.quiet_button(StoryContent.text(entry[1]), 14)
		tile.name = "Tab_" + entry[0]
		tile.custom_minimum_size = Vector2(0, 76)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.icon = preload("res://scripts/ui/line_icons.gd").make(entry[2])
		tile.pressed.connect(show_section.bind(entry[0]))
		tiles.add_child(tile)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var scrollbar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color.TRANSPARENT
	track.content_margin_left = 3
	track.content_margin_right = 3
	scrollbar.add_theme_stylebox_override("scroll", track)
	var thumb := track.duplicate() as StyleBoxFlat
	thumb.bg_color = Color(0.83, 0.81, 0.74, 0.38)
	thumb.set_corner_radius_all(3)
	scrollbar.add_theme_stylebox_override("grabber", thumb)
	scrollbar.add_theme_stylebox_override("grabber_highlight", thumb)
	scrollbar.add_theme_stylebox_override("grabber_pressed", thumb)
	content.add_child(scroll)
	body = UiStyle.vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	home_button = UiStyle.quiet_button(StoryContent.text("⌂   Домой"), 16)
	home_button.name = "PhoneHome"
	home_button.pressed.connect(show_section.bind("home"))
	content.add_child(home_button)
	WalletAdapter.state_changed.connect(_update_wallet)
	_notification_sound = AudioStreamPlayer.new()
	_notification_sound.stream = preload("res://assets/audio/phone_vibration.wav")
	_notification_sound.volume_db = -19
	_notification_sound.bus = &"UI"
	add_child(_notification_sound)
	GameState.state_changed.connect(_update_work_badge)
	_update_work_badge()
	hide()


func open_phone() -> void:
	show()
	Sound.play(self, "click")
	tiles.get_node("Tab_messages").text = StoryContent.text("Сообщения") if GameState.has_flag("phone_messages_read") else StoryContent.text("Сообщения •")
	show_section("home")
	_process(0.0)
	if _entrance:
		_entrance.kill()
	modulate.a = 1.0
	handset.scale = Vector2.ONE
	if not GameState.settings.reduced_motion:
		modulate.a = 0.0
		_entrance = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		handset.pivot_offset = handset.size * 0.5
		handset.scale = Vector2.ONE * 0.985
		_entrance.set_parallel(true)
		_entrance.tween_property(self, "modulate:a", 1.0, 0.16)
		_entrance.tween_property(handset, "scale", Vector2.ONE, 0.16)


func _process(_delta: float) -> void:
	if not visible:
		return
	var minutes := int(GameState.apartment_minutes)
	time_label.text = "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


func show_section(id: String, refresh_balance: bool = true) -> void:
	section = id
	scroll.scroll_vertical = 0
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	balance_label = null
	status_label = null
	refresh_button = null
	tiles.visible = id == "home"
	home_button.visible = not tiles.visible
	app_title.text = StoryContent.text("Приложения")
	for entry in APPS:
		if entry[0] == id:
			app_title.text = StoryContent.text(entry[1])
	match id:
		"contacts":
			for contact in phone_data.get("contacts", []):
				_card(str(contact.name), str(contact.description))
		"calls":
			if phone_data.get("calls", []).is_empty():
				_card(StoryContent.text("Нет звонков"), StoryContent.text("История появится по мере прохождения сюжета."))
			else:
				for call in phone_data.calls:
					_card(str(call.get("name", "")), str(call.get("description", "")))
		"messages":
			if not GameState.has_flag("phone_messages_read"):
				GameState.set_flag("phone_messages_read")
				GameState.save_game()
				GameState.request_story("job_lost")
			for message in phone_data.get("messages", []):
				_card(str(message.sender) + "  ·  " + str(message.time), str(message.text))
		"finance":
			_card(StoryContent.text("Игровые средства"), str(GameState.game_cash) + StoryContent.text(" условных единиц"))
			_wallet_card(StoryContent.text("Тестовый кошелёк"))
		"zcash":
			_wallet_card(StoryContent.text("Доступный баланс · Zcash Testnet"))
			apps.render_wallet()
		"work":
			apps.render_work()
		"privacy":
			apps.render_privacy()
	if refresh_balance and id in ["finance", "zcash"]:
		WalletAdapter.refresh()


func _card(title: String, description: String) -> void:
	var card := UiStyle.quiet_panel(0.35)
	body.add_child(card)
	var stack := UiStyle.vbox(5)
	card.add_child(UiStyle.margin(stack, 4))
	stack.add_child(UiStyle.label(title, 15, UiStyle.TEAL))
	stack.add_child(UiStyle.wrapped_label(description, 15))


func _wallet_card(title: String) -> void:
	var card := UiStyle.quiet_panel(0.35)
	body.add_child(card)
	var stack := UiStyle.vbox(5)
	card.add_child(UiStyle.margin(stack, 4))
	stack.add_child(UiStyle.label(title, 15, UiStyle.TEAL))
	balance_label = UiStyle.label("", 22)
	balance_label.name = "WalletBalance"
	stack.add_child(balance_label)
	status_label = UiStyle.wrapped_label("", 14, UiStyle.MUTED)
	status_label.name = "WalletStatus"
	stack.add_child(status_label)
	refresh_button = UiStyle.quiet_button(StoryContent.text("Обновить"), 14)
	refresh_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	refresh_button.pressed.connect(WalletAdapter.refresh)
	stack.add_child(refresh_button)
	_update_wallet()


func _update_wallet() -> void:
	if not is_instance_valid(balance_label) or not is_instance_valid(status_label):
		return
	balance_label.text = WalletAdapter.balance_text()
	status_label.text = WalletAdapter.detail
	if WalletAdapter.height >= 0:
		status_label.text += StoryContent.text("\nВысота блока: %d") % WalletAdapter.height
	if not WalletAdapter.last_verified.is_empty():
		status_label.text += StoryContent.text("\nПроверено: ") + WalletAdapter.last_verified.replace("T", " ")
	refresh_button.disabled = WalletAdapter.busy


func _update_work_badge() -> void:
	var current := {}
	for id in GameState.artist_orders:
		if GameState.artist_order(id).status == "PAID":
			current[id] = true
			if _observing_payments and not _paid_orders.has(id):
				_notification_sound.play()
				payment_received.emit()
	var count := current.size()
	tiles.get_node("Tab_work").text = "Obsidian Arts · %d" % count if count > 0 else "Obsidian Arts"
	_paid_orders = current
	_observing_payments = true
