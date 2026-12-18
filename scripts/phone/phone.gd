extends Control

signal close_requested
var phone_data: Dictionary
var body: VBoxContainer
var section := "messages"
var balance_label: Label
var status_label: Label
var refresh_button: Button
var tabs: Dictionary = {}


func _ready() -> void:
	UiStyle.full_rect(self)
	phone_data = StoryContent.read_dictionary("res://data/phone.json")
	var dimmer := UiStyle.screen_dimmer()
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	panel.custom_minimum_size = Vector2(740, 600)
	center.add_child(panel)
	var content := UiStyle.vbox(16)
	panel.add_child(UiStyle.margin(content, 14))
	var header := UiStyle.hbox()
	content.add_child(header)
	var title := UiStyle.label("Телефон", 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UiStyle.button("Закрыть  [P]")
	close.pressed.connect(func(): close_requested.emit())
	header.add_child(close)
	var navigation := UiStyle.hbox(6)
	content.add_child(navigation)
	for entry in [["contacts", "Контакты"], ["calls", "Звонки"], ["messages", "Сообщения"], ["finance", "Финансы"], ["zcash", "Zcash"]]:
		var button := UiStyle.button(entry[1])
		button.name = "Tab_" + entry[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(show_section.bind(entry[0]))
		navigation.add_child(button)
		tabs[entry[0]] = button
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	body = UiStyle.vbox(12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	WalletAdapter.state_changed.connect(_update_wallet)
	hide()


func open_phone() -> void:
	show()
	show_section(section)


func show_section(id: String) -> void:
	section = id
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
			body.add_child(UiStyle.label("Контакты", 25))
			for contact in phone_data.get("contacts", []):
				_card(str(contact.name), str(contact.description))
		"calls":
			body.add_child(UiStyle.label("История звонков", 25))
			if phone_data.get("calls", []).is_empty():
				_card("Нет звонков", "История появится по мере прохождения сюжета.")
			else:
				for call in phone_data.calls:
					_card(str(call.get("name", "")), str(call.get("description", "")))
		"messages":
			body.add_child(UiStyle.label("Сообщения", 25))
			for message in phone_data.get("messages", []):
				_card(str(message.sender) + "  ·  " + str(message.time), str(message.text))
		"finance":
			body.add_child(UiStyle.label("Финансы", 25))
			_card("Игровые средства", str(GameState.game_cash) + " условных единиц")
			_wallet_card("Тестовый кошелёк")
		"zcash":
			body.add_child(UiStyle.label("Zcash Testnet", 25))
			_wallet_card("Баланс zecd")
			body.add_child(UiStyle.wrapped_label("TAZ — тестовые средства без реальной денежной стоимости. В версии 0.0.1 доступны чтение статуса и баланса. Платежи появятся после отдельного согласования.", 18, UiStyle.MUTED))
	if id in ["finance", "zcash"]:
		WalletAdapter.refresh()


func _card(title: String, description: String) -> void:
	var card := UiStyle.panel()
	body.add_child(card)
	var stack := UiStyle.vbox(5)
	card.add_child(stack)
	stack.add_child(UiStyle.label(title, 20, UiStyle.TEAL))
	stack.add_child(UiStyle.wrapped_label(description, 19))


func _wallet_card(title: String) -> void:
	var card := UiStyle.panel()
	body.add_child(card)
	var stack := UiStyle.vbox(8)
	card.add_child(stack)
	stack.add_child(UiStyle.label(title, 20, UiStyle.TEAL))
	balance_label = UiStyle.label("", 30)
	balance_label.name = "WalletBalance"
	stack.add_child(balance_label)
	status_label = UiStyle.wrapped_label("", 17, UiStyle.MUTED)
	status_label.name = "WalletStatus"
	stack.add_child(status_label)
	refresh_button = UiStyle.button("Обновить")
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
