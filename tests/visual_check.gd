extends SceneTree

var directory := ""


func _initialize() -> void:
	call_deferred("_run")


func _capture(title: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png(directory.path_join(title + ".png"))
	print(title, ": ", result)


func _run() -> void:
	directory = OS.get_environment("ZBW_SCREENSHOT_DIR")
	if directory.is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	var state := root.get_node("GameState")
	state.settings.reduced_motion = true
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await process_frame
	await process_frame
	await _capture("menu")
	var menu := current_scene
	menu.settings_button.pressed.emit()
	await _capture("menu_settings")
	state.controls_hint_pending = true
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await process_frame
	await process_frame
	var room := current_scene
	await _capture("apartment")
	room._toggle_tasks()
	await _capture("tasks")
	room.close_overlay()
	room._show_pause()
	await _capture("pause")
	room._show_settings()
	await _capture("settings")
	room._settings_back()
	room.close_overlay()
	room._interact()
	await _capture("dialogue")
	room.dialogue.close_dialogue()
	room._show_phone()
	await _capture("phone")
	room.phone.show_section("finance")
	var wallet := root.get_node("WalletAdapter")
	while wallet.busy:
		await wallet.state_changed
	await _capture("finance")
	room.phone.show_section("zcash")
	await _capture("zcash")
	room.close_overlay()
	room._show_map()
	await _capture("map")
	room.close_overlay()
	for entry in [["hallway", 245.0], ["kitchen", 512.0], ["workroom", 815.0]]:
		if not room._load_room(entry[0], entry[1]):
			printerr("Could not open room: ", entry[0])
			quit(1)
			return
		await _capture(entry[0])
		if entry[0] == "hallway":
			room.player.position.x = room.player.right_limit
			await _capture("hallway_right")
	quit()
