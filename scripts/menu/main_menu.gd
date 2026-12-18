extends Control

const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
var settings_panel: Control
var continue_button: Button


func _ready() -> void:
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/art/apartment/background.svg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UiStyle.full_rect(bg)
	var dimmer := UiStyle.screen_dimmer(0.78)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	panel.custom_minimum_size.x = 430
	center.add_child(panel)
	var box := UiStyle.vbox(14)
	panel.add_child(UiStyle.margin(box, 24))
	box.add_child(UiStyle.label("Сюжетное приключение", 30))
	box.add_child(UiStyle.label("Zcash Build Weekend · 0.0.1", 17, UiStyle.MUTED))
	_add_button(box, "Новая игра", "NewGameButton", _new_game, true)
	continue_button = _add_button(box, "Продолжить", "ContinueButton", _continue_game)
	continue_button.disabled = not GameState.has_save()
	_add_button(box, "Настройки", "SettingsButton", _open_settings)
	_add_button(box, "Выход", "ExitButton", func(): get_tree().quit())
	settings_panel = SettingsPanel.new()
	add_child(settings_panel)
	settings_panel.close_requested.connect(func(): settings_panel.hide())


func _add_button(box: VBoxContainer, title: String, node_name: String, callback: Callable, accent: bool = false) -> Button:
	var button := UiStyle.button(title, accent)
	button.name = node_name
	button.pressed.connect(callback)
	box.add_child(button)
	return button


func _new_game() -> void:
	if GameState.has_save():
		var confirmation := ConfirmationDialog.new()
		confirmation.title = "Новая игра"
		confirmation.dialog_text = "Начать заново? Текущее сохранение будет заменено."
		confirmation.confirmed.connect(_begin)
		confirmation.confirmed.connect(confirmation.queue_free)
		confirmation.canceled.connect(confirmation.queue_free)
		add_child(confirmation)
		confirmation.popup_centered()
	else:
		_begin()


func _begin() -> void:
	GameState.begin_new_game()
	get_tree().change_scene_to_file("res://scenes/intro/intro.tscn")


func _continue_game() -> void:
	if GameState.load_game():
		var target := "res://scenes/intro/intro.tscn" if GameState.location == "intro" else "res://scenes/locations/apartment.tscn"
		get_tree().change_scene_to_file(target)
	else:
		continue_button.disabled = true


func _open_settings() -> void:
	settings_panel.show()


func _unhandled_input(event: InputEvent) -> void:
	if settings_panel.visible and event.is_action_pressed("pause_game"):
		settings_panel.hide()
		get_viewport().set_input_as_handled()
