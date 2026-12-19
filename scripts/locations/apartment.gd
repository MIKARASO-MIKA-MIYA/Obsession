extends Node2D

const DialoguePanel = preload("res://scripts/dialogue/dialogue_panel.gd")
const PhonePanel = preload("res://scripts/phone/phone.gd")
const CityMap = preload("res://scripts/map/city_map.gd")
const PausePanel = preload("res://scripts/ui/pause_panel.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const EpisodePanel = preload("res://scripts/ui/episode_panel.gd")

@onready var player = $Characters/Player
@onready var camera: Camera2D = $Characters/Player/RoomCamera
@onready var objects: Node2D = $Objects
@onready var canvas: CanvasLayer = $UI
@onready var room_art: Sprite2D = $Background/RoomArt
var rooms: Dictionary
var items: Array[ApartmentItem] = []
var nearest: ApartmentItem
var overlay := ""
var hud: Control
var room_label: Label
var task_label: Label
var prompt: Label
var dialogue: Control
var phone: Control
var city_map: Control
var pause: Control
var settings: Control
var episode: Control


func _ready() -> void:
	GameState.location = GameState.APARTMENT
	rooms = StoryContent.read_dictionary("res://data/apartment.json").get("rooms", {})
	_build_hud()
	if not _load_room(GameState.apartment_room, GameState.player_x):
		_load_room(GameState.INITIAL_ROOM, GameState.INITIAL_X)
	dialogue = DialoguePanel.new()
	dialogue.name = "Dialogue"
	canvas.add_child(dialogue)
	dialogue.finished.connect(_dialogue_finished)
	phone = PhonePanel.new()
	phone.name = "Phone"
	canvas.add_child(phone)
	phone.close_requested.connect(close_overlay)
	city_map = CityMap.new()
	city_map.name = "Map"
	canvas.add_child(city_map)
	city_map.close_requested.connect(close_overlay)
	city_map.travel_requested.connect(_travel)
	pause = PausePanel.new()
	pause.name = "Pause"
	canvas.add_child(pause)
	pause.resume_requested.connect(close_overlay)
	pause.settings_requested.connect(_show_settings)
	pause.menu_requested.connect(_return_to_menu)
	settings = SettingsPanel.new()
	settings.name = "Settings"
	canvas.add_child(settings)
	settings.close_requested.connect(_settings_back)
	episode = EpisodePanel.new()
	episode.name = "Episode"
	canvas.add_child(episode)
	episode.menu_requested.connect(_return_to_menu)
	GameState.state_changed.connect(_update_task)
	GameState.settings_changed.connect(_update_camera_motion)
	_update_task()
	if GameState.has_flag("episode_completed"):
		_show_episode()
	elif not GameState.settings.reduced_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


func _build_hud() -> void:
	hud = Control.new()
	hud.name = "HUD"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud)
	UiStyle.full_rect(hud)
	var header := UiStyle.panel()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(header)
	header.position = Vector2(28, 20)
	var box := UiStyle.vbox(4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(box)
	room_label = UiStyle.label("", 26)
	box.add_child(room_label)
	task_label = UiStyle.label("", 18, UiStyle.AMBER)
	box.add_child(task_label)
	var controls := UiStyle.panel()
	hud.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls.offset_left = -484
	controls.offset_right = -26
	controls.offset_top = 20
	var actions := UiStyle.hbox(6)
	controls.add_child(actions)
	_add_hud_button(actions, "Телефон  P", _show_phone)
	_add_hud_button(actions, "Карта  M", _show_map)
	_add_hud_button(actions, "Пауза  Esc", _show_pause)
	var bottom := UiStyle.label("A / D  Движение     ·     E  Взаимодействие", 17, UiStyle.PAPER)
	hud.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 30
	bottom.offset_top = -40
	prompt = UiStyle.label("", 21, UiStyle.AMBER)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -79
	prompt.offset_bottom = -47


func _add_hud_button(container: HBoxContainer, title: String, handler: Callable) -> void:
	var button := UiStyle.button(title)
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(handler)
	container.add_child(button)


func _update_task() -> void:
	task_label.text = "Осмотреть квартиру  (%d/2)" % GameState.progress()
	if GameState.has_flag("apartment_exit_unlocked"):
		task_label.text = "Можно выйти из квартиры"


func _load_room(id: String, spawn_x: float) -> bool:
	if not rooms.has(id):
		return false
	var room: Dictionary = rooms[id]
	var texture := load(str(room.background)) as Texture2D
	if texture == null:
		return false
	room_art.texture = texture
	room_art.scale = Vector2.ONE * (float(camera.limit_bottom) / texture.get_height())
	room_label.text = str(room.name)
	nearest = null
	prompt.text = ""
	for item in items:
		objects.remove_child(item)
		item.queue_free()
	items.clear()
	for config in room.items:
		var item := ApartmentItem.new()
		item.configure(config)
		objects.add_child(item)
		items.append(item)
	GameState.apartment_room = id
	camera.limit_right = roundi(texture.get_width() * room_art.scale.x)
	player.right_limit = camera.limit_right - player.RIGHT_MARGIN
	player.position.x = clampf(spawn_x, player.LEFT_MARGIN, player.right_limit)
	GameState.player_x = player.position.x
	_update_camera_motion()
	return true


func _update_camera_motion() -> void:
	camera.position_smoothing_enabled = not GameState.settings.reduced_motion
	camera.reset_smoothing()
	camera.force_update_scroll()


func _process(_delta: float) -> void:
	if overlay != "":
		return
	var next: ApartmentItem
	for item in items:
		if item.in_range(player.position.x) and (next == null or item.distance_to(player.position.x) < next.distance_to(player.position.x)):
			next = item
	if nearest != next:
		if is_instance_valid(nearest):
			nearest.set_highlight(false)
		nearest = next
		if nearest:
			nearest.set_highlight(true)
	if nearest:
		prompt.text = "[E]  " + str(nearest.config.name)
		var flag := str(nearest.config.get("complete_flag", ""))
		if not flag.is_empty() and GameState.has_flag(flag):
			prompt.text += "  ✓"
	else:
		prompt.text = ""


func _set_overlay(value: String) -> void:
	overlay = value
	player.controls_enabled = value.is_empty()
	hud.visible = value.is_empty()
	if nearest:
		nearest.set_highlight(value.is_empty())


func _interact() -> void:
	if overlay != "" or not is_instance_valid(nearest):
		return
	var target_room := str(nearest.config.get("target_room", ""))
	if not target_room.is_empty():
		if _load_room(target_room, float(nearest.config.arrival_x)):
			GameState.save_game()
		return
	var id := nearest.dialogue_id()
	if id.is_empty():
		return
	_set_overlay("dialogue")
	if not dialogue.start_dialogue(id):
		close_overlay()


func _dialogue_finished() -> void:
	GameState.save_game()
	if GameState.has_flag("episode_completed"):
		_show_episode()
	else:
		close_overlay()


func _show_phone() -> void:
	if overlay == "":
		_set_overlay("phone")
		phone.open_phone()


func _show_map() -> void:
	if overlay == "":
		_set_overlay("map")
		city_map.open_map()


func _show_pause() -> void:
	if overlay == "":
		GameState.save_game()
		_set_overlay("pause")
		pause.show()


func _show_settings() -> void:
	pause.hide()
	_set_overlay("settings")
	settings.show()


func _settings_back() -> void:
	settings.hide()
	_set_overlay("pause")
	pause.show()


func _show_episode() -> void:
	dialogue.hide()
	_set_overlay("episode")
	episode.show()


func close_overlay() -> void:
	phone.hide()
	city_map.hide()
	pause.hide()
	settings.hide()
	_set_overlay("")


func _travel(id: String, path: String) -> void:
	GameState.location = id
	GameState.save_game()
	get_tree().change_scene_to_file(path)


func _return_to_menu() -> void:
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		match overlay:
			"": _show_pause()
			"settings": _settings_back()
			"dialogue": dialogue.close_dialogue()
			"episode": pass
			_: close_overlay()
	elif event.is_action_pressed("phone"):
		get_viewport().set_input_as_handled()
		if overlay == "phone":
			close_overlay()
		else:
			_show_phone()
	elif event.is_action_pressed("city_map"):
		get_viewport().set_input_as_handled()
		if overlay == "map":
			close_overlay()
		else:
			_show_map()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if overlay == "dialogue":
			dialogue.advance()
		else:
			_interact()
