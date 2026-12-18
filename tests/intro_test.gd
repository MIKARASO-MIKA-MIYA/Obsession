extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		printerr("Set ZBW_TEST_DATA_DIR to a fresh directory.")
		quit(2)
		return
	var state := root.get_node("GameState")
	state.settings.reduced_motion = false
	state.begin_new_game()
	change_scene_to_file("res://scenes/intro/intro.tscn")
	await process_frame
	await process_frame
	var intro := current_scene
	var fades_in: bool = intro.line_label.modulate.a < 1.0
	await create_timer(0.8).timeout
	fades_in = fades_in and intro.line_label.modulate.a > 0.95
	print("INTRO_FADE_IN=", "PASS" if fades_in else "FAIL")
	for i in intro.lines.size():
		intro.advance()
	var fade_started: bool = intro.transition_running
	await create_timer(0.8).timeout
	var completed: bool = fade_started and current_scene.name == "Apartment" and state.has_flag("intro_completed")
	print("INTRO_FULL_AND_TRANSITION=", "PASS" if completed else "FAIL")
	quit(0 if fades_in and completed else 1)
