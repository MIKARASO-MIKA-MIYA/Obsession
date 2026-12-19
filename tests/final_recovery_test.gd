extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, title: String) -> void:
	print("PASS " if value else "FAIL ", title)
	if not value:
		failures += 1


func frames() -> void:
	for _i in 4:
		await process_frame


func _run() -> void:
	var directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if directory.is_empty():
		quit(2)
		return
	var state := root.get_node("GameState")
	state.settings.reduced_motion = true
	state.begin_new_game()
	state.complete_intro()
	check(state.artist_transition("mountains", "ACCEPTED"), "accepted artist saved")
	state.player_x = 400
	check(state.save_game(), "second valid save preserves predecessor")
	var file := FileAccess.open(directory.path_join("progress.json"), FileAccess.WRITE)
	file.store_string('{"version":["bad"],"flags":{}}')
	file.close()
	check(state.has_save() and state.load_game() and state.loaded_backup, "corrupt primary recovers previous slot")
	check(state.artist_order("mountains").status == "ACCEPTED", "accepted order retained in previous slot")
	check(state.save_game() and state.load_game() and not state.loaded_backup, "next valid save repairs primary")
	state.set_flag("episode_completed")
	state.save_game()
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await frames()
	var apartment := current_scene
	var resume := apartment.find_child("EpisodeResumeArtist", true, false) as Button
	check(apartment.episode.visible and resume != null and resume.visible, "episode offers return for active work")
	if resume != null:
		resume.pressed.emit()
	await frames()
	check(apartment.overlay.is_empty() and apartment.player.controls_enabled and not state.has_flag("episode_completed"),
		"return restores movement and saves cleared finale")
	check(state.load_game() and not state.has_flag("episode_completed") and state.artist_order("mountains").status == "ACCEPTED",
		"return remains after load without changing order")
	quit(0 if failures == 0 else 1)
