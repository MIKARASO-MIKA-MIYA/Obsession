extends SceneTree

const WORLD_KEYS := {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"interact": KEY_E,
	"phone": KEY_P,
	"city_map": KEY_M,
	"tasks": KEY_Q,
	"pause_game": KEY_ESCAPE,
}

var failures := 0
var state: Node
var wallet: Node


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS ", title)
	else:
		failures += 1
		printerr("FAIL ", title)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func press_world_key(action: String, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.device = 0
	event.physical_keycode = WORLD_KEYS[action]
	event.pressed = pressed
	Input.parse_input_event(event)


func key(action: String) -> void:
	for pressed in [true, false]:
		if WORLD_KEYS.has(action):
			press_world_key(action, pressed)
		else:
			var event := InputEventAction.new()
			event.action = action
			event.pressed = pressed
			Input.parse_input_event(event)
		await frames()


func go_to_x(room: Node, x: float) -> void:
	room.player.position.x = x
	state.player_x = x
	await frames()


func go_to_item(room: Node, id: String) -> float:
	for item in room.items:
		if item.config.id == id:
			var x := float(item.config.interaction_x)
			await go_to_x(room, x)
			return x
	check(false, "missing item: " + id)
	return 0.0


func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		printerr("Set ZBW_TEST_DATA_DIR to a fresh directory.")
		quit(2)
		return
	for binding in [["move_left", KEY_LEFT], ["move_right", KEY_RIGHT]]:
		var arrow := InputEventKey.new()
		arrow.device = 0
		arrow.physical_keycode = binding[1]
		arrow.pressed = true
		check(arrow.is_action_pressed(binding[0]), "physical arrow triggers " + binding[0])
	state.settings.reduced_motion = true
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames()
	var menu := current_scene
	check(menu != null and menu.name == "MainMenu", "main menu opens")
	if not menu:
		quit(1)
		return
	check(menu.find_child("ContinueButton", true, false).disabled, "Continue disabled without save")
	check(menu.new_game_button.has_focus() and menu.selected_button == menu.new_game_button, "menu selects New Game by default")
	await key("ui_down")
	check(menu.settings_button.has_focus() and menu.selected_button == menu.settings_button, "keyboard skips unavailable Continue")
	await key("ui_up")
	check(menu.new_game_button.has_focus(), "keyboard returns to New Game")
	menu.exit_button.mouse_entered.emit()
	check(menu.exit_button.has_focus() and menu.selected_button == menu.exit_button, "hover selects button")
	check(is_equal_approx(menu.selection_marker.position.y, menu.exit_button.position.y + (menu.exit_button.size.y - menu.selection_marker.size.y) * 0.5), "selection marker follows menu focus")
	menu.find_child("SettingsButton", true, false).pressed.emit()
	check(menu.settings_panel.visible, "settings opens")
	check(menu.settings_panel.fullscreen.has_focus(), "settings receives keyboard focus")
	menu.settings_panel.fullscreen.button_pressed = true
	check(state.settings.fullscreen, "fullscreen switch updates settings")
	menu.settings_panel.fullscreen.button_pressed = false
	menu.settings_panel.reduced_motion.button_pressed = false
	check(not state.settings.reduced_motion, "animation switch updates settings")
	menu.settings_panel.reduced_motion.button_pressed = true
	state.load_settings()
	check(state.settings.reduced_motion and not state.settings.fullscreen, "settings persist locally")
	menu.settings_panel.close_requested.emit()
	check(menu.settings_button.has_focus(), "settings returns menu focus")
	menu.find_child("NewGameButton", true, false).pressed.emit()
	await frames()
	check(current_scene.name == "Intro", "new game starts intro")
	current_scene.advance()
	await create_timer(0.65).timeout
	check(current_scene.line_index == 1, "intro advances")
	var skip := InputEventKey.new()
	skip.keycode = KEY_ESCAPE
	skip.pressed = true
	Input.parse_input_event(skip)
	await frames()
	var room := current_scene
	check(room.name == "Apartment" and state.apartment_room == "bedroom" and state.has_flag("intro_completed"), "intro skip starts in bedroom")
	var arrival_shortcuts := room.hud.find_child("ArrivalShortcuts", true, false) as Control
	check(arrival_shortcuts != null and arrival_shortcuts.visible and not state.controls_hint_pending, "prologue shows controls once")
	await key("tasks")
	check(room.tasks.visible and not room.player.controls_enabled and room.tasks.summary.text.ends_with("(0/2)"), "Q opens current tasks")
	await key("tasks")
	check(not room.tasks.visible and room.player.controls_enabled, "Q closes tasks and restores movement")
	room.task_button.pressed.emit()
	check(room.tasks.visible, "HUD goal opens tasks")
	await key("pause_game")
	check(not room.tasks.visible and not room.pause.visible, "Esc closes tasks without pausing")
	var x: float = room.player.position.x
	press_world_key("move_right", true)
	await create_timer(0.22).timeout
	press_world_key("move_right", false)
	await frames()
	check(room.player.position.x > x and room.player.facing == 1, "movement right")
	press_world_key("move_left", true)
	await create_timer(0.12).timeout
	press_world_key("move_left", false)
	await frames()
	check(room.player.facing == -1 and room.player.animation_state == "Idle", "movement left and idle")
	await go_to_x(room, 1190)
	press_world_key("move_right", true)
	await create_timer(0.1).timeout
	press_world_key("move_right", false)
	check(is_equal_approx(room.player.position.x, 1190), "right boundary")
	await go_to_x(room, 85)
	press_world_key("move_left", true)
	await create_timer(0.1).timeout
	press_world_key("move_left", false)
	check(is_equal_approx(room.player.position.x, 85), "left boundary")
	await go_to_x(room, 205)
	await key("interact")
	check(room.overlay == "dialogue" and room.dialogue.current.kind == "thought", "bed and inner monologue")
	await key("tasks")
	check(room.overlay == "dialogue" and not room.tasks.visible, "task hotkey leaves dialogue open")
	x = room.player.position.x
	press_world_key("move_right", true)
	await create_timer(0.15).timeout
	press_world_key("move_right", false)
	check(is_equal_approx(room.player.position.x, x), "dialogue blocks movement")
	await key("interact")
	check(room.dialogue.current.text.contains("Матрас"), "sequential dialogue")
	await key("interact")
	await go_to_x(room, 1126)
	await key("interact")
	check(state.apartment_room == "hallway" and room.nearest.config.id == "bedroom_door", "bedroom door leads to hallway")
	await go_to_x(room, 1190)
	press_world_key("move_right", true)
	await create_timer(0.2).timeout
	press_world_key("move_right", false)
	await frames()
	check(room.player.position.x > 1190 and room.camera.get_screen_center_position().x > 640, "hallway scrolls beyond one screen")
	await go_to_x(room, room.player.right_limit)
	press_world_key("move_right", true)
	await create_timer(0.1).timeout
	press_world_key("move_right", false)
	check(is_equal_approx(room.player.position.x, room.player.right_limit), "hallway stops at the far edge")
	check(is_equal_approx(room.camera.get_screen_center_position().x, room.camera.limit_right - 640.0), "camera stays inside the hallway")
	await go_to_item(room, "bedroom_door")
	await key("interact")
	check(state.apartment_room == "bedroom" and is_equal_approx(room.player.position.x, 1126), "hallway door returns to bedroom")
	check(is_equal_approx(room.camera.get_screen_center_position().x, 640.0), "bedroom camera stays fixed after scrolling")
	await key("interact")
	await go_to_item(room, "door")
	await key("interact")
	check(room.dialogue.current.text.contains("осмотреть") and not state.has_flag("apartment_exit_unlocked"), "front door locked")
	await key("interact")
	await go_to_item(room, "workroom_door")
	await key("interact")
	check(state.apartment_room == "workroom", "hallway door leads to workroom")
	await go_to_x(room, 815)
	await key("interact")
	check(room.dialogue.current.text.contains("бумаги"), "desk interaction")
	await key("pause_game")
	await go_to_x(room, 1126)
	await key("interact")
	check(state.apartment_room == "hallway", "workroom door returns to hallway")
	await go_to_item(room, "kitchen_door")
	await key("interact")
	check(state.apartment_room == "kitchen", "hallway door leads to kitchen")
	await go_to_x(room, 512)
	await key("interact")
	check(state.has_flag("refrigerator_checked") and not state.has_flag("apartment_exit_unlocked"), "fridge and flag")
	check(room.dialogue.current.text == "Чёрт, а нормальной еды-то нет... Вот что значит на поставках сидеть.", "Dareks fridge opening")
	await key("interact")
	check(room.dialogue.current.text == "Ладно, глянем... М-м-м, батончик и энергос? Роскошный выбор.", "Dareks fridge second line")
	await key("interact")
	await go_to_x(room, 165)
	await key("interact")
	check(state.apartment_room == "hallway", "kitchen door returns to hallway")
	var saved_x := await go_to_item(room, "rent")
	await key("interact")
	check(state.has_flag("rent_notice_read") and not state.has_flag("apartment_exit_unlocked"), "rent read, work still required")
	await key("interact")
	check(room.dialogue.current.text == "Оплата аренды... Чёрт, забыл! И как назло работы лишился...", "Dareks rent first line")
	await key("interact")
	check(room.dialogue.current.text == "Ладно, этот месяц закрою на выданную ЗП... А дальше?.. Рисовать на заказ остаётся?", "Dareks rent second line")
	check(room.dialogue.actions.get_child_count() == 2, "dialogue choices")
	room.dialogue.actions.get_child(0).pressed.emit()
	check(state.has_flag("rent_resolve_choice"), "choice branches and events")
	await key("interact")
	await key("tasks")
	check(room.tasks.summary.text.ends_with("(2/2)") and room.tasks.exit_task.visible, "tasks show completed objectives and the artist goal")
	await key("tasks")
	await key("phone")
	check(room.phone.visible and not room.player.controls_enabled, "phone opens and blocks movement")
	check(room.phone.section == "home", "phone opens to the app grid")
	room.phone.find_child("Tab_messages", true, false).pressed.emit()
	var message_labels: Array[Node] = room.phone.body.find_children("*", "Label", true, false)
	check(room.phone.section == "messages" and message_labels.any(func(label: Label): return label.text.contains("Напоминание об аренде")), "fictional message")
	for section in ["contacts", "calls", "finance", "zcash"]:
		room.phone.home_button.pressed.emit()
		var app := room.phone.find_child("Tab_" + section, true, false) as Button
		check(app.is_visible_in_tree(), "app reachable from home " + section)
		app.pressed.emit()
		check(room.phone.section == section and room.phone.body.get_child_count() > 0 and not room.phone.tiles.visible, "phone " + section)
	check(state.has_flag("phone_messages_read"), "phone saves read state")
	check(wallet.status == "unconfigured" and room.phone.balance_label.text == "Недоступен", "unconfigured wallet and honest balance")
	await key("phone")
	await key("city_map")
	check(room.city_map.visible and not room.player.controls_enabled, "map opens and blocks movement")
	check(room.city_map.map_area.get_node("Location_office").disabled and room.city_map.map_area.get_node("Location_downtown").disabled, "locked map locations")
	check(not room.city_map.map_area.get_node("Location_apartment").disabled, "current map location")
	state.apply_events([{"type": "unlock_location", "location": "office"}])
	room.city_map.open_map()
	check(not room.city_map.map_area.get_node("Location_office").disabled, "future map unlock")
	state.set_flag("location_office_unlocked", false)
	await key("pause_game")
	await key("pause_game")
	check(room.pause.visible and not room.player.controls_enabled, "pause")
	room.pause.settings_requested.emit()
	check(room.settings.visible, "settings from pause")
	await key("pause_game")
	await key("pause_game")
	check(room.overlay == "" and room.player.controls_enabled, "resume gameplay")
	check(state.save_game(), "save succeeds")
	room._return_to_menu()
	await frames()
	menu = current_scene
	check(not menu.find_child("ContinueButton", true, false).disabled, "Continue enabled")
	menu.new_game_button.pressed.emit()
	check(menu.confirmation_panel.visible and menu.confirmation_panel.cancel_button.has_focus(), "New Game requires confirmation with existing save")
	menu.confirmation_panel.cancel_button.pressed.emit()
	check(not menu.confirmation_panel.visible and menu.new_game_button.has_focus(), "cancel returns menu focus")
	check(state.has_save() and state.has_flag("rent_notice_read"), "cancel preserves existing progress")
	state.flags.clear()
	menu.find_child("ContinueButton", true, false).pressed.emit()
	await frames()
	room = current_scene
	check(room.name == "Apartment" and state.has_flag("rent_notice_read") and state.has_flag("refrigerator_checked"), "continue restores scene and flags")
	check(room.hud.find_child("ArrivalShortcuts", true, false) == null, "continue skips the first-arrival controls")
	check(state.apartment_room == "hallway" and is_equal_approx(room.player.position.x, saved_x), "continue restores room and position")
	await go_to_item(room, "door")
	await key("interact")
	check(room.dialogue.current.get("show_chapter_goal", false) and not room.episode.visible,
		"door points to the first commission before approval")
	room.dialogue.actions.get_child(0).pressed.emit()
	await frames()
	check(state.artist_transition("mountains", "ACCEPTED"), "accepted commission fixture")
	# The graphical Artist Flow covers every brush anchor. Seed its outcome here.
	state.artist_orders.mountains.status = "COMPLETED"
	check(state.artist_transition("mountains", "SUBMITTED") and state.artist_transition("mountains", "APPROVED"),
		"commission submitted and approved offline")
	await key("interact")
	check(room.dialogue.actions.get_child_count() == 2, "unlocked door choices")
	if room.dialogue.actions.get_child_count() == 2:
		room.dialogue.actions.get_child(0).pressed.emit()
	check(state.has_flag("episode_completed") and room.episode.visible, "episode completion")
	check(state.load_game() and state.has_flag("episode_completed"), "completed state persisted")
	room._return_to_menu()
	await frames()
	menu = current_scene
	menu.new_game_button.pressed.emit()
	menu.confirmation_panel.find_child("ConfirmButton", true, false).pressed.emit()
	await frames()
	check(current_scene.name == "Intro" and state.location == "intro", "confirm starts a new game")
	check(state.load_game() and not state.has_flag("episode_completed"), "confirmed new game replaces previous progress")
	print("SMOKE failures=", failures)
	quit(1 if failures else 0)
