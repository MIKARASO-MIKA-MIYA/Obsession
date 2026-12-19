extends Control

signal close_requested
const WorkApps = preload("res://scripts/phone/phone_work_apps.gd")
var apps: RefCounted
var phone_data: Dictionary
var body: VBoxContainer
var scroll: ScrollContainer
var section := "messages"
var balance_label: Label
var status_label: Label
var refresh_button: Button
var tabs: Dictionary = {}


func _ready() -> void:
	UiStyle.full_rect(self)
	apps = WorkApps.new(self)
	phone_data = StoryContent.read_dictionary("res://data/phone.json")
	var dimmer := UiStyle.screen_dimmer(0.34)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.quiet_panel(0.91)
	panel.custom_minimum_size = Vector2(730, 540)
	center.add_child(panel)
	var content := UiStyle.vbox(10)
	panel.add_child(UiStyle.margin(content, 10))
	var header := UiStyle.hbox(12)
	content.add_child(header)
	var title := MenuStyle.label("Телефон", 27, MenuStyle.PAPER, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UiStyle.quiet_button("Закрыть  P", 14)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): close_requested.emit())
	header.add_child(close)
	var navigation := UiStyle.hbox(3)
	content.add_child(navigation)
	for entry in [["contacts", "Контакты"], ["calls", "Звонки"], ["messages", "Сообщения"], ["finance", "Финансы"], ["zcash", "Zcash"], ["work", "Работа"], ["privacy", "Приватность"]]:
		var button := UiStyle.quiet_button(entry[1], 14)
		button.name = "Tab_" + entry[0]
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var selected_style := button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		selected_style.bg_color = Color(0.88, 0.84, 0.74, 0.08)
		selected_style.border_color = Color(0.81, 0.73, 0.59, 0.60)
		selected_style.set_border_width_all(0)
		selected_style.border_width_bottom = 1
		button.add_theme_stylebox_override("disabled", selected_style)
		button.add_theme_color_override("font_disabled_color", UiStyle.PAPER)
		button.pressed.connect(show_section.bind(entry[0]))
		navigation.add_child(button)
		tabs[entry[0]] = button
	content.add_child(MenuStyle.rule())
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
	WalletAdapter.state_changed.connect(_update_wallet)
	GameState.state_changed.connect(_update_work_badge)
	_update_work_badge()
	hide()


func open_phone() -> void:
	show()
	show_section(section)


func show_section(id: String, refresh_balance: bool = true) -> void:
	section = id
	scroll.scroll_vertical = 0
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	balance_label = null
	status_label = null
	refresh_button = null
	for key in tabs:
		tabs[key].disabled = key == section
	match id:
		"contacts":
			for contact in phone_data.get("contacts", []):
				_card(str(contact.name), str(contact.description))
		"calls":
			if phone_data.get("calls", []).is_empty():
				_card("Нет звонков", "История появится по мере прохождения сюжета.")
			else:
				for call in phone_data.calls:
					_card(str(call.get("name", "")), str(call.get("description", "")))
		"messages":
			for message in phone_data.get("messages", []):
				_card(str(message.sender) + "  ·  " + str(message.time), str(message.text))
		"finance":
			_card("Игровые средства", str(GameState.game_cash) + " условных единиц")
			_wallet_card("Тестовый кошелёк")
		"zcash":
			_wallet_card("Доступный баланс · Zcash Testnet")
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
	refresh_button = UiStyle.quiet_button("Обновить", 14)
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
		status_label.text += "\nВысота блока: %d" % WalletAdapter.height
	if not WalletAdapter.last_verified.is_empty():
		status_label.text += "\nПроверено: " + WalletAdapter.last_verified.replace("T", " ")
	refresh_button.disabled = WalletAdapter.busy


func _update_work_badge() -> void:
	var paid := 0
	for order in GameState.artist_orders.values():
		if order.status == "PAID":
			paid += 1
	tabs.work.text = "Работа · %d" % paid if paid > 0 else "Работа"
