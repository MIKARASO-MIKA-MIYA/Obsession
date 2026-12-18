extends SceneTree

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


func key(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await frames()
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await frames()


func go_to_x(room: Node, x: float) -> void:
	room.player.position.x = x
	state.player_x = x
	await frames()


func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		printerr("Set ZBW_TEST_DATA_DIR to a fresh directory.")
		quit(2)
		return
	state.settings.reduced_motion = true
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames()
	var menu := current_scene
	check(menu != null and menu.name == "MainMenu", "main menu opens")
	if not menu:
		quit(1)
		return
	check(menu.find_child("ContinueButton", true, false).disabled, "Continue disabled without save")
	menu.find_child("SettingsButton", true, false).pressed.emit()
	check(menu.settings_panel.visible, "settings opens")
	menu.settings_panel.close_requested.emit()
	menu.find_child("NewGameButton", true, false).pressed.emit()
	await frames()
	check(current_scene.name == "Intro", "new game starts intro")
	current_scene.advance()
	check(current_scene.line_index == 1, "intro advances")
	current_scene.find_child("SkipButton", true, false).pressed.emit()
	await frames()
	var room := current_scene
	check(room.name == "Apartment" and state.has_flag("intro_completed"), "intro skip and apartment")
	var x: float = room.player.position.x
	Input.action_press("move_right")
	await create_timer(0.22).timeout
	Input.action_release("move_right")
	await frames()
	check(room.player.position.x > x and room.player.facing == 1, "movement right")
	Input.action_press("move_left")
	await create_timer(0.12).timeout
	Input.action_release("move_left")
	await frames()
	check(room.player.facing == -1 and room.player.animation_state == "Idle", "movement left and idle")
	await go_to_x(room, 1190)
	Input.action_press("move_right")
	await create_timer(0.1).timeout
	Input.action_release("move_right")
	check(is_equal_approx(room.player.position.x, 1190), "right boundary")
	await go_to_x(room, 85)
	Input.action_press("move_left")
	await create_timer(0.1).timeout
	Input.action_release("move_left")
	check(is_equal_approx(room.player.position.x, 85), "left boundary")
	await go_to_x(room, 1126)
	await key("interact")
	check(room.dialogue.current.text.contains("осмотреть") and not state.has_flag("apartment_exit_unlocked"), "door locked")
	await key("interact")
	await go_to_x(room, 205)
	await key("interact")
	check(room.overlay == "dialogue" and room.dialogue.current.kind == "thought", "bed and inner monologue")
	x = room.player.position.x
	Input.action_press("move_right")
	await create_timer(0.15).timeout
	Input.action_release("move_right")
	check(is_equal_approx(room.player.position.x, x), "dialogue blocks movement")
	await key("interact")
	check(room.dialogue.current.text.contains("Матрас"), "sequential dialogue")
	await key("interact")
	await go_to_x(room, 815)
	await key("interact")
	check(room.dialogue.current.text.contains("бумаги"), "desk interaction")
	await key("pause_game")
	await go_to_x(room, 410)
	await key("interact")
	check(state.has_flag("refrigerator_checked") and not state.has_flag("apartment_exit_unlocked"), "fridge and flag")
	await key("interact")
	await key("interact")
	await go_to_x(room, 981)
	await key("interact")
	check(state.has_flag("rent_notice_read") and state.has_flag("apartment_exit_unlocked"), "rent and exit unlock")
	await key("interact")
	check(room.dialogue.actions.get_child_count() == 2, "dialogue choices")
	room.dialogue.actions.get_child(0).pressed.emit()
	check(state.has_flag("rent_resolve_choice"), "choice branches and events")
	await key("interact")
	await key("phone")
	check(room.phone.visible and not room.player.controls_enabled, "phone opens and blocks movement")
	check(room.phone.section == "messages" and room.phone.body.get_child_count() == 2, "fictional message")
	for section in ["contacts", "calls", "finance", "zcash"]:
		room.phone.show_section(section)
		check(room.phone.section == section and room.phone.body.get_child_count() >= 2, "phone " + section)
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
	state.flags.clear()
	menu.find_child("ContinueButton", true, false).pressed.emit()
	await frames()
	room = current_scene
	check(room.name == "Apartment" and state.has_flag("rent_notice_read") and state.has_flag("refrigerator_checked"), "continue restores scene and flags")
	check(is_equal_approx(room.player.position.x, 981), "continue restores position")
	await go_to_x(room, 1126)
	await key("interact")
	check(room.dialogue.actions.get_child_count() == 2, "unlocked door choices")
	room.dialogue.actions.get_child(0).pressed.emit()
	check(state.has_flag("episode_completed") and room.episode.visible, "episode completion")
	check(state.load_game() and state.has_flag("episode_completed"), "completed state persisted")
	print("SMOKE failures=", failures)
	quit(1 if failures else 0)
