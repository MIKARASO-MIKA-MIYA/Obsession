extends Node2D

const ArtistDesktop = preload("res://scripts/artist/desktop.gd")
const ArtistWorkbench = preload("res://scripts/artist/workbench.gd")
const DialoguePanel = preload("res://scripts/dialogue/dialogue_panel.gd")
const PhonePanel = preload("res://scripts/phone/phone.gd")
const CityMap = preload("res://scripts/map/city_map.gd")
const PausePanel = preload("res://scripts/ui/pause_panel.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const EpisodePanel = preload("res://scripts/ui/episode_panel.gd")
const TasksPanel = preload("res://scripts/ui/tasks_panel.gd")
const PHONE_ICON := preload("res://assets/art/ui/phone.png")
const MAP_ICON := preload("res://assets/art/ui/map.png")
const PAUSE_ICON := preload("res://assets/art/ui/pause.png")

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
var task_button: Button
var prompt: Label
var dialogue: Control
var phone: Control
var city_map: Control
var pause: Control
var settings: Control
var episode: Control
var tasks: Control
var desktop: Control
var workbench: Node2D
var artist_dialogues: Array[String] = []


func _ready() -> void:
	GameState.location = GameState.APARTMENT
	rooms = StoryContent.read_dictionary("res://data/apartment.json").get("rooms", {})
	_build_hud()
	workbench = ArtistWorkbench.new()
	$Background.add_child(workbench)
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
	desktop = ArtistDesktop.new()
	canvas.add_child(desktop)
	desktop.closed.connect(_close_artist_screen)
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
	tasks = TasksPanel.new()
	tasks.name = "Tasks"
	canvas.add_child(tasks)
	tasks.close_requested.connect(close_overlay)
	episode = EpisodePanel.new()
	episode.name = "Episode"
	canvas.add_child(episode)
	episode.menu_requested.connect(_return_to_menu)
	GameState.state_changed.connect(_update_task)
	GameState.artist_dialogue_requested.connect(_consume_artist_dialogues)
	_consume_artist_dialogues()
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
	var header := UiStyle.quiet_panel()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(header)
	header.position = Vector2(28, 20)
	var box := UiStyle.vbox(0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(box)
	room_label = MenuStyle.label("", 22, MenuStyle.PAPER, true)
	box.add_child(room_label)
	task_button = UiStyle.quiet_button("", 14)
	task_button.name = "TasksButton"
	task_button.tooltip_text = "Задания"
	task_button.pressed.connect(_toggle_tasks)
	box.add_child(task_button)
	var controls := UiStyle.quiet_panel()
	hud.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	controls.offset_left = -28
	controls.offset_right = -28
	controls.offset_top = 20
	controls.offset_bottom = 20
	var actions := UiStyle.hbox(3)
	controls.add_child(actions)
	_add_hud_button(actions, "P", "Телефон", PHONE_ICON, _show_phone)
	_add_hud_button(actions, "M", "Карта", MAP_ICON, _show_map)
	_add_hud_button(actions, "Esc", "Пауза", PAUSE_ICON, _show_pause)
	var bottom := UiStyle.quiet_panel()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 28
	bottom.offset_top = -49
	bottom.offset_bottom = -14
	var shortcuts := UiStyle.hbox(13)
	bottom.add_child(shortcuts)
	shortcuts.add_child(UiStyle.key_hint("A / D", "Движение"))
	shortcuts.add_child(UiStyle.key_hint("E", "Взаимодействие"))
	if GameState.controls_hint_pending:
		GameState.controls_hint_pending = false
		var arrival_shortcuts := UiStyle.hbox(13)
		arrival_shortcuts.name = "ArrivalShortcuts"
		shortcuts.add_child(arrival_shortcuts)
		for entry in [["Q", "Задания"], ["P", "Телефон"], ["M", "Карта"], ["Esc", "Пауза"]]:
			arrival_shortcuts.add_child(UiStyle.key_hint(entry[0], entry[1]))
		arrival_shortcuts.visibility_changed.connect(bottom.reset_size)
		get_tree().create_timer(14.0).timeout.connect(arrival_shortcuts.hide)
	prompt = UiStyle.label("", 17, UiStyle.PAPER)
	prompt.add_theme_color_override("font_shadow_color", Color(0.08, 0.09, 0.08, 0.86))
	prompt.add_theme_constant_override("shadow_offset_y", 1)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -80
	prompt.offset_bottom = -52


func _add_hud_button(container: HBoxContainer, shortcut: String, title: String, icon: Texture2D, handler: Callable) -> void:
	var button := UiStyle.quiet_button(shortcut, 14)
	button.tooltip_text = title
	button.icon = icon
	button.add_theme_constant_override("icon_max_width", 15)
	button.pressed.connect(handler)
	container.add_child(button)


func _update_task() -> void:
	task_button.text = "Осмотреть квартиру (%d/2)  [Q]" % GameState.progress()
	if GameState.has_flag("apartment_exit_unlocked"):
		task_button.text = "Можно выйти из квартиры  [Q]"


func _load_room(id: String, spawn_x: float) -> bool:
	if not rooms.has(id):
		return false
	var room: Dictionary = rooms[id]
	var texture := load(str(room.background)) as Texture2D
	if texture == null:
		return false
	room_art.texture = texture
	workbench.visible = id == "workroom"
	if workbench.visible:
		workbench.refresh_picture()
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
	if nearest.config.get("computer", false) or nearest.config.get("easel", false):
		var easel: bool = nearest.config.get("easel", false)
		_set_overlay("easel" if easel else "computer")
		workbench.set_seated(not easel)
		player.visible = easel
		desktop.open_desktop(easel)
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


func _toggle_tasks() -> void:
	if overlay == "tasks":
		close_overlay()
	elif overlay.is_empty():
		_set_overlay("tasks")
		tasks.open_tasks()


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
	tasks.hide()
	pause.hide()
	settings.hide()
	_set_overlay("")
	_show_artist_dialogue.call_deferred()


func _close_artist_screen() -> void:
	var was_computer := overlay == "computer"
	player.show()
	workbench.set_seated(false)
	workbench.refresh_picture()
	close_overlay()
	if was_computer:
		_queue_artist_dialogue("computer_closed")


func _consume_artist_dialogues() -> void:
	for id in GameState.take_artist_dialogues():
		_queue_artist_dialogue(id)


func _queue_artist_dialogue(id: String) -> void:
	if dialogue.conversations.has(id):
		artist_dialogues.append(id)
		_show_artist_dialogue.call_deferred()


func _show_artist_dialogue() -> void:
	if overlay.is_empty() and not artist_dialogues.is_empty():
		_set_overlay("dialogue")
		if not dialogue.start_dialogue(artist_dialogues.pop_front()):
			close_overlay()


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
			"computer", "easel": desktop.close_desktop()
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
	elif event.is_action_pressed("tasks"):
		get_viewport().set_input_as_handled()
		_toggle_tasks()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if overlay == "dialogue":
			dialogue.advance()
		else:
			_interact()
