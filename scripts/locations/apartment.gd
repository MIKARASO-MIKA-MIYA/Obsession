extends Node2D

const Score = preload("res://scripts/art/score.gd")
var score: AudioStreamPlayer
var score_fade: Tween

const ApartmentTime = preload("res://scripts/art/apartment_time.gd")
const ApartmentLight = preload("res://scripts/art/apartment_light.gd")
const ArtistDesktop = preload("res://scripts/artist/desktop.gd")
const ArtistWorkbench = preload("res://scripts/artist/workbench.gd")
const DialoguePanel = preload("res://scripts/dialogue/dialogue_panel.gd")
const PhonePanel = preload("res://scripts/phone/phone.gd")
const CityMap = preload("res://scripts/map/city_map.gd")
const PausePanel = preload("res://scripts/ui/pause_panel.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const EpisodePanel = preload("res://scripts/ui/episode_panel.gd")
const TasksPanel = preload("res://scripts/ui/tasks_panel.gd")
const Sound = preload("res://scripts/art/redesign_sound.gd")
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
var clock_label: Label
var period_label: Label
var clock_panel: PanelContainer
var clock_actions: HBoxContainer
var task_button: Button
var artist_hint: Label
var recovery_hint: Label
var prompt: Label
var portfolio_hint: HBoxContainer
var dialogue: Control
var phone: Control
var city_map: Control
var pause: Control
var settings: Control
var episode: Control
var tasks: Control
var desktop: Control
var workbench: Node2D
var apartment_light: CanvasLayer
var interaction_pill: PanelContainer
var interaction_fade: Tween
var controls_hint: Control
var toast: Label
var toast_version := 0
var artist_dialogues: Array[String] = []
var story_queue: Array[String] = []
var story_panel: PanelContainer
var story_label: Label
var story_current := ""
var story_remaining := 0.0
var story_fade: Tween
var story_dismissing := false


func _ready() -> void:
	GameState.location = GameState.APARTMENT
	rooms = StoryContent.read_dictionary("res://data/apartment.json").get("rooms", {})
	canvas.layer = 2
	apartment_light = ApartmentLight.new()
	add_child(apartment_light)
	_build_hud()
	Sound.play(self, "room", "Ambience", -22.0)
	score = Score.play(self, Score.FIRST_LIGHT, -16.0)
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
	desktop.artwork_completed.connect(_announce.bind(StoryContent.text("Иллюстрация готова · в портфолио")))
	desktop.world_occlusion_changed.connect(_set_desktop_world_occlusion)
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
	episode.resume_artist_requested.connect(_resume_artist_after_episode)
	_build_story_panel()
	canvas.move_child(toast.get_parent(), -1)
	GameState.state_changed.connect(_update_task)
	GameState.artist_dialogue_requested.connect(_consume_artist_dialogues)
	_consume_artist_dialogues()
	GameState.restore_story_events()
	if not GameState.has_flag("episode_completed") and GameState.apartment_room == "bedroom":
		GameState.request_story("waking")
	GameState.settings_changed.connect(_update_camera_motion)
	GameState.settings_changed.connect(_update_controls_hint)
	_update_controls_hint()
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
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(header)
	header.position = Vector2(28, 20)
	var box := UiStyle.vbox(3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(box)
	room_label = MenuStyle.label("", 28, MenuStyle.PAPER, true)
	box.add_child(room_label)
	box.add_child(MenuStyle.rule(Color("ad8f5e")))
	task_button = UiStyle.quiet_button("", 15)
	task_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	task_button.name = "TasksButton"
	task_button.tooltip_text = StoryContent.text("Задания")
	task_button.pressed.connect(_toggle_tasks)
	box.add_child(task_button)
	artist_hint = UiStyle.wrapped_label("", 15, UiStyle.TEAL)
	artist_hint.custom_minimum_size.x = 285
	box.add_child(artist_hint)
	recovery_hint = UiStyle.wrapped_label(StoryContent.text("Восстановлено резервное сохранение"), 14, UiStyle.AMBER)
	recovery_hint.visible = GameState.loaded_backup
	box.add_child(recovery_hint)
	if recovery_hint.visible:
		get_tree().create_timer(9.0).timeout.connect(recovery_hint.hide)
	clock_panel = PanelContainer.new()
	clock_panel.name = "ApartmentClock"
	clock_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	clock_panel.z_index = 8
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(clock_panel)
	clock_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	clock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	clock_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	clock_panel.offset_right = -23
	clock_panel.offset_bottom = -23
	clock_panel.offset_left = -23
	clock_panel.offset_top = -23
	var tray := UiStyle.vbox(3)
	clock_panel.add_child(tray)
	var time_row := UiStyle.hbox(10)
	tray.add_child(time_row)
	period_label = UiStyle.label("", 15, UiStyle.TEAL)
	period_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	period_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_row.add_child(period_label)
	clock_label = MenuStyle.label("", 31, UiStyle.PAPER, true)
	clock_label.name = "TimeOfDay"
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock_label.tooltip_text = StoryContent.text("Игровое время")
	clock_label.custom_minimum_size.x = 70
	time_row.add_child(clock_label)
	_update_clock()
	clock_actions = UiStyle.hbox(4)
	tray.add_child(clock_actions)
	_add_hud_button(clock_actions, "P", StoryContent.text("Телефон"), PHONE_ICON, _show_phone)
	_add_hud_button(clock_actions, "Q", StoryContent.text("Задания"), preload("res://scripts/ui/line_icons.gd").make("tasks"), _toggle_tasks)
	_add_hud_button(clock_actions, "M", StoryContent.text("Карта"), MAP_ICON, _show_map)
	_add_hud_button(clock_actions, "Esc", StoryContent.text("Пауза"), PAUSE_ICON, _show_pause)
	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	controls_hint = bottom
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 28
	bottom.offset_top = -49
	bottom.offset_bottom = -14
	var shortcuts := UiStyle.hbox(13)
	bottom.add_child(shortcuts)
	shortcuts.add_child(UiStyle.key_hint("A / D", StoryContent.text("Движение")))
	shortcuts.add_child(UiStyle.key_hint("E", StoryContent.text("Взаимодействие")))
	if GameState.controls_hint_pending:
		GameState.controls_hint_pending = false
		var arrival_shortcuts := UiStyle.hbox(13)
		arrival_shortcuts.name = "ArrivalShortcuts"
		shortcuts.add_child(arrival_shortcuts)
		for entry in [["Q", StoryContent.text("Задания")], ["P", StoryContent.text("Телефон")], ["M", StoryContent.text("Карта")], ["Esc", StoryContent.text("Пауза")]]:
			arrival_shortcuts.add_child(UiStyle.key_hint(entry[0], entry[1]))
		arrival_shortcuts.visibility_changed.connect(bottom.reset_size)
		get_tree().create_timer(14.0).timeout.connect(arrival_shortcuts.hide)
	interaction_pill = UiStyle.quiet_panel(0.79)
	interaction_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(interaction_pill)
	interaction_pill.modulate.a = 0.0
	interaction_pill.hide()
	var hint := UiStyle.hbox(12)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := UiStyle.key_hint("E", "", 22)
	hint.add_child(key)
	prompt = UiStyle.label("", 16, UiStyle.PAPER)
	hint.add_child(prompt)
	var choices := UiStyle.vbox(5)
	interaction_pill.add_child(choices)
	choices.add_child(hint)
	portfolio_hint = UiStyle.key_hint("F", StoryContent.text("Портфолио"), 22)
	choices.add_child(portfolio_hint)
	for label in [room_label, artist_hint, period_label, clock_label]:
		label.add_theme_color_override("font_shadow_color", Color(0.03, 0.04, 0.05, 0.95))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
	var notices := CenterContainer.new()
	canvas.add_child(notices)
	UiStyle.full_rect(notices)
	notices.offset_top = 24
	notices.offset_bottom = -625
	notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast = UiStyle.label("", 20, UiStyle.PAPER)
	toast.add_theme_color_override("font_outline_color", Color("151f20"))
	toast.add_theme_constant_override("outline_size", 10)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notices.add_child(toast)
	toast.hide()


func _announce(message: String) -> void:
	toast_version += 1
	var version := toast_version
	toast.text = message
	toast.show()
	get_tree().create_timer(4.0).timeout.connect(func():
		if toast_version == version:
			toast.hide())


func _build_story_panel() -> void:
	story_panel = UiStyle.quiet_panel(0.88)
	story_panel.name = "StoryThought"
	story_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(story_panel)
	story_panel.anchor_left = 0.5
	story_panel.anchor_right = 0.5
	story_panel.anchor_top = 1.0
	story_panel.anchor_bottom = 1.0
	story_panel.offset_left = -390
	story_panel.offset_right = 390
	story_panel.offset_top = -110
	story_panel.offset_bottom = -55
	story_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	story_label = UiStyle.wrapped_label("", 18)
	story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_panel.add_child(story_label)
	story_panel.hide()


func _update_story(delta: float) -> void:
	if story_dismissing:
		return
	var room_visible := overlay.is_empty() and not has_node("PrologueReveal")
	var next: String = story_current if not story_current.is_empty() else (story_queue.front() if not story_queue.is_empty() else "")
	var can_draw := overlay == "easel" and next == "drawing_started"
	if not room_visible and not can_draw:
		story_panel.hide()
		return
	if story_current.is_empty() and not story_queue.is_empty():
		var id: String = story_queue.pop_front()
		if GameState.has_flag("story_seen_" + id):
			return
		var conversation: Dictionary = dialogue.conversations.get(id, {})
		if conversation.is_empty():
			return
		story_current = id
		story_label.text = str(conversation.nodes[conversation.start].text)
		story_remaining = maxf(3.0, 1.0 + story_label.text.length() / 18.0)
		GameState.mark_story_seen(id)
		story_panel.modulate.a = 0.0 if not GameState.settings.reduced_motion else 1.0
		story_panel.show()
		if not GameState.settings.reduced_motion:
			story_fade = create_tween()
			story_fade.tween_property(story_panel, "modulate:a", 1.0, 0.22)
	if not story_current.is_empty():
		story_panel.show()
		story_remaining -= delta
		if story_remaining <= 0.0:
			_dismiss_story()


func _dismiss_story() -> void:
	if story_current.is_empty() or story_dismissing:
		return
	if story_fade:
		story_fade.kill()
	if GameState.settings.reduced_motion:
		_finish_story_thought()
	else:
		story_dismissing = true
		story_fade = create_tween()
		story_fade.tween_property(story_panel, "modulate:a", 0.0, 0.22)
		story_fade.tween_callback(_finish_story_thought)


func _finish_story_thought() -> void:
	story_current = ""
	story_dismissing = false
	story_panel.hide()


func _update_controls_hint() -> void:
	controls_hint.visible = GameState.settings.show_controls


func _add_hud_button(container: HBoxContainer, shortcut: String, title: String, icon: Texture2D, handler: Callable) -> void:
	var button := UiStyle.quiet_button(shortcut, 14)
	button.tooltip_text = title
	button.icon = icon
	button.add_theme_constant_override("icon_max_width", 15)
	button.pressed.connect(handler)
	container.add_child(button)


func _update_task() -> void:
	var goal := GameState.active_artist_hint()
	artist_hint.text = goal
	artist_hint.visible = not goal.is_empty() and GameState.progress() < 2
	task_button.text = StoryContent.text("Осмотреть квартиру · %d/2") % GameState.progress()
	if GameState.progress() == 2:
		task_button.text = GameState.chapter_goal()


func _load_room(id: String, spawn_x: float) -> bool:
	if not rooms.has(id):
		return false
	var room: Dictionary = rooms[id]
	var texture := load(str(room.background)) as Texture2D
	if texture == null:
		return false
	room_art.texture = texture
	workbench.visible = id == "workroom"
	apartment_light.room = id
	if workbench.visible:
		workbench.refresh_picture()
	var art_size := texture.get_size()
	var crop: Array = room.get("art_crop", [])
	room_art.region_enabled = crop.size() == 4
	if room_art.region_enabled:
		room_art.region_rect = Rect2(crop[0], crop[1], crop[2], crop[3])
		art_size = room_art.region_rect.size
	var vertical_scale := float(camera.limit_bottom) / art_size.y
	var room_width := float(room.get("art_width", art_size.x * vertical_scale))
	room_art.scale = Vector2(room_width / art_size.x, vertical_scale)
	room_label.text = str(room.name)
	nearest = null
	_fade_prompt(false)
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
	camera.limit_right = roundi(room_width)
	player.right_limit = camera.limit_right - player.RIGHT_MARGIN
	player.position.x = clampf(spawn_x, player.LEFT_MARGIN, player.right_limit)
	GameState.player_x = player.position.x
	_update_camera_motion()
	return true


func _update_camera_motion() -> void:
	camera.position_smoothing_enabled = not GameState.settings.reduced_motion
	camera.reset_smoothing()
	camera.force_update_scroll()


func _update_clock() -> void:
	var minutes := posmod(int(GameState.apartment_minutes), int(ApartmentTime.MINUTES_PER_DAY))
	var label := "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]
	if clock_label.text != label:
		clock_label.text = label
		var period := ApartmentTime.label(GameState.apartment_minutes)
		var icon: String = {StoryContent.text("Ночь"): "☾", StoryContent.text("Утро"): "◐", StoryContent.text("День"): "☀", StoryContent.text("Вечер"): "◒"}[period]
		period_label.text = icon + "  " + period


func _process(delta: float) -> void:
	if overlay not in ["pause", "settings", "episode"]:
		GameState.apartment_minutes = fposmod(GameState.apartment_minutes + delta / ApartmentTime.SECONDS_PER_MINUTE,
			ApartmentTime.MINUTES_PER_DAY)
	_update_clock()
	if is_instance_valid(story_panel):
		_update_story(delta)
	if not overlay.is_empty():
		return
	var next: ApartmentItem
	for item in items:
		if item.in_range(player.position.x) and (next == null or item.distance_to(player.position.x) < next.distance_to(player.position.x)):
			next = item
	if nearest != next:
		_fade_prompt(is_instance_valid(next))
		if is_instance_valid(nearest):
			nearest.set_highlight(false)
		nearest = next
		if nearest:
			nearest.set_highlight(true)
	if nearest:
		portfolio_hint.visible = nearest.config.get("easel", false)
		prompt.text = str(nearest.config.name)
		var flag := str(nearest.config.get("complete_flag", ""))
		if not flag.is_empty() and GameState.has_flag(flag):
			prompt.text += "  ✓"
		_position_action()



func _fade_prompt(present: bool) -> void:
	if interaction_fade:
		interaction_fade.kill()
	if GameState.settings.reduced_motion:
		interaction_pill.modulate.a = 1.0 if present else 0.0
		interaction_pill.visible = present
		return
	if present:
		interaction_pill.show()
	interaction_fade = create_tween()
	interaction_fade.tween_property(interaction_pill, "modulate:a", 1.0 if present else 0.0, 0.14)
	if not present:
		interaction_fade.tween_callback(interaction_pill.hide)


func _actor_screen() -> Vector2:
	return get_viewport().get_canvas_transform() * player.global_position


func _position_action() -> void:
	var marker := get_viewport().get_canvas_transform() * nearest.global_position
	var viewport_size := get_viewport_rect().size
	interaction_pill.reset_size()
	var bounds := interaction_pill.get_combined_minimum_size()
	interaction_pill.position = Vector2(
		clampf(marker.x + 13, 16, viewport_size.x - bounds.x - 16),
		clampf(marker.y - bounds.y - 10, 120, viewport_size.y - bounds.y - 86))


func _set_overlay(value: String) -> void:
	overlay = value
	if score_fade:
		score_fade.kill()
	var level := -11.0 if value in ["easel", "episode"] else -22.0 if value == "dialogue" else -16.0
	score_fade = create_tween()
	score_fade.tween_property(score, "volume_db", level, 0.75)
	player.controls_enabled = value.is_empty()
	player.pose_hint = value
	hud.visible = value.is_empty()
	clock_panel.visible = value in ["", "dialogue", "easel"]
	clock_actions.visible = value.is_empty()
	clock_panel.reset_size()
	if nearest:
		nearest.set_highlight(value.is_empty())


func _interact() -> void:
	if overlay != "" or not is_instance_valid(nearest):
		return
	player.gesture()
	var target_room := str(nearest.config.get("target_room", ""))
	if not target_room.is_empty():
		Sound.play(self, "door", "SFX")
		if _load_room(target_room, float(nearest.config.arrival_x)):
			GameState.save_game()
		return
	Sound.play(self, "interact", "SFX", -20.0)
	if nearest.config.get("computer", false) or nearest.config.get("easel", false):
		var easel: bool = nearest.config.get("easel", false)
		_set_overlay("easel" if easel else "computer")
		apartment_light.monitor_active = not easel
		if easel:
			desktop.easel_thought = dialogue.latest_thought()
			desktop.open_desktop(true)
		else:
			GameState.request_story("computer_first")
			player.hide()
			Sound.play(self, "chair", "SFX")
			workbench.animate_seat(true, func(): desktop.open_desktop(false))
		return
	var id := nearest.dialogue_id()
	if id == "door_locked" and GameState.apartment_inspected():
		id = "door_work"
	if id.is_empty():
		return
	_set_overlay("dialogue")
	if not dialogue.start_dialogue(id, _actor_screen().x):
		close_overlay()


func _dialogue_finished() -> void:
	GameState.save_game()
	if GameState.has_flag("episode_completed"):
		_show_episode()
	else:
		close_overlay()


func _show_phone() -> void:
	if overlay == "":
		GameState.request_story("phone_check")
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
	episode.show_episode(GameState.active_artist_hint())


func _resume_artist_after_episode() -> void:
	if GameState.resume_artist_after_episode():
		episode.hide()
		close_overlay()
	else:
		episode.show_save_error()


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
	if was_computer:
		apartment_light.monitor_active = false
		Sound.play(self, "chair", "SFX")
		workbench.animate_seat(false, _finish_artist_screen.bind(true))
	else:
		_finish_artist_screen(false)


func _set_desktop_world_occlusion(occluded: bool) -> void:
	$Background.visible = not occluded
	$Characters.visible = not occluded
	$Objects.visible = not occluded
	apartment_light.visible = not occluded
	apartment_light.set_process(not occluded)


func _finish_artist_screen(was_computer: bool) -> void:
	player.show()
	workbench.refresh_picture()
	close_overlay()
	if was_computer:
		_queue_artist_dialogue("computer_closed")


func _consume_artist_dialogues() -> void:
	for id in GameState.take_artist_dialogues():
		_queue_artist_dialogue(id)


func _queue_artist_dialogue(id: String) -> void:
	var conversation: Dictionary = dialogue.conversations.get(id, {})
	if conversation.is_empty():
		return
	if conversation.get("notification", false):
		if GameState.has_flag("story_seen_" + id) or id in story_queue or story_current == id:
			return
		if id.begins_with("order_accepted") or id == "drawing_started":
			story_queue.push_front(id)
		else:
			story_queue.append(id)
		return
	artist_dialogues.append(id)
	_show_artist_dialogue.call_deferred()


func _show_artist_dialogue() -> void:
	if overlay.is_empty() and not artist_dialogues.is_empty():
		_set_overlay("dialogue")
		if not dialogue.start_dialogue(artist_dialogues.pop_front(), _actor_screen().x):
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
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		if overlay.is_empty() and is_instance_valid(nearest) and nearest.config.get("easel", false):
			get_viewport().set_input_as_handled()
			_set_overlay("easel")
			desktop.open_desktop(true, "portfolio")
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if overlay.is_empty() and story_panel.visible:
			_dismiss_story()
		if overlay == "dialogue":
			dialogue.advance()
		else:
			_interact()
