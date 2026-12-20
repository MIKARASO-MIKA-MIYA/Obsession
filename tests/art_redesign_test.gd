extends "res://tests/artist_flow_test.gd"

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _snapshot_pose(prefix: String, count: int) -> void:
	var images: Array[Image] = []
	for index in count:
		await RenderingServer.frame_post_draw
		images.append(root.get_texture().get_image())
		if index < count - 1:
			await create_timer(0.045).timeout
	for index in images.size():
		var path := screenshots.path_join("%s-%02d.png" % [prefix, index])
		check(images[index].save_png(path) == OK, "capture " + prefix)


func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	phase = "layout"
	screenshots = OS.get_environment("ZBW_SCREENSHOT_DIR")
	if screenshots.is_empty() or OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		print("Requires isolated save and screenshot directories")
		quit(2)
		return
	print("AUDIO_DRIVER=", AudioServer.get_driver_name(), " PID=", OS.get_process_id())
	print("RESOLUTION=", root.size)
	for bus in ["Master", "Music", "Ambience", "SFX", "UI"]:
		check(AudioServer.get_bus_index(bus) >= 0, "audio bus " + bus)
	state.settings.reduced_motion = false
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames(12)
	await snapshot("00-menu")
	current_scene.new_game_button.pressed.emit()
	await frames()
	var skip := InputEventKey.new()
	skip.keycode = KEY_ESCAPE
	skip.pressed = true
	Input.parse_input_event(skip)
	await create_timer(1.75).timeout
	room = current_scene
	check(room.clock_label.text.begins_with("17:"), "HUD shows fictional apartment time")
	await snapshot("01-character-and-apartment")
	var idle_rect: Rect2 = room.player.idle_sprite.region_rect
	var idle_texture: Texture2D = room.player.idle_sprite.texture
	var idle_scale: Vector2 = room.player.idle_sprite.scale
	var stable := true
	for _sample in range(16):
		await create_timer(0.23).timeout
		stable = stable and room.player.idle_sprite.region_rect == idle_rect \
			and room.player.idle_sprite.texture == idle_texture and room.player.idle_sprite.scale == idle_scale
	check(stable, "idle keeps the same artwork, crop and scale for a complete breathing cycle")
	await approach("bed")
	await action("interact")
	await create_timer(0.44).timeout
	check(room.dialogue.active and room.dialogue.line_label.visible_characters >= 0, "dialogue starts revealing characters")
	key(KEY_ENTER, true)
	await frames(2)
	key(KEY_ENTER, false)
	check(room.dialogue.line_label.visible_characters == -1, "Enter reveals a line immediately")
	await snapshot("01b-dialogue")
	await action("interact")
	check(room.dialogue._transcript.size() == 2, "E advances to the next authored line")
	check(room.dialogue._log.visible and room.dialogue._log_entries.get_child_count() == 1,
		"previous line is shown above the live dialogue")
	check(room.dialogue.portrait.is_visible_in_tree(), "inner dialogue shows the hero portrait")
	check(room.clock_panel.is_visible_in_tree(), "clock stays visible during dialogue")
	# Wait for the next minute without advancing the dialogue manually.
	var dialogue_time := float(state.apartment_minutes)
	await create_timer(0.15).timeout
	check(state.apartment_minutes > dialogue_time, "clock continues during dialogue")
	await snapshot("01c-dialogue-history")
	await press("DialogueHistory")
	check(not room.dialogue._log.visible, "history can be collapsed")
	await press("DialogueHistory")
	check(room.dialogue._log.visible, "history can be expanded again")
	await action("pause_game")
	await create_timer(0.36).timeout
	check(room.overlay.is_empty() and room.player.controls_enabled, "Esc closes dialogue and returns movement")
	key(KEY_RIGHT, true)
	var walk_frames := {}
	for index in 10:
		await create_timer(0.075).timeout
		await snapshot("walk-%02d" % index)
		walk_frames[room.player.walk_sprite.region_rect] = true
		print("WALK_SAMPLE index=", index, " x=", snappedf(room.player.position.x, 0.1), " frame_rect=", room.player.walk_sprite.region_rect, " state=", room.player.animation_state)
	key(KEY_RIGHT, false)
	check(walk_frames.size() >= 4, "real arrow input cycles distinct walk poses")
	await create_timer(0.25).timeout
	check(room.player.animation_state == "Idle", "arrow release stops the character")
	await snapshot("02-stop")
	await approach("hall_door")
	await action("interact")
	await snapshot("03-hallway")
	await approach("kitchen_door")
	await action("interact")
	await approach("fridge")
	check(state.apartment_room == "kitchen", "enters the kitchen")
	await snapshot("03b-kitchen")
	await action("interact")
	check(state.has_flag("refrigerator_checked"), "fridge interaction records the inspection")
	await action("pause_game")
	await approach("hall_door")
	await action("interact")
	await approach("rent")
	await action("interact")
	await action("interact")
	await action("interact")
	await action("interact")
	check(room.dialogue.actions.get_child_count() == 2, "rent scene shows both authored answers")
	await snapshot("03c-dialogue-choices")
	await action("pause_game")
	await create_timer(0.25).timeout
	await approach("workroom_door")
	await action("interact")
	await approach("artist_computer")
	var before_periods: float = state.apartment_minutes
	for entry in [[7.0, "Утро", "morning"], [12.0, "День", "day"], [18.0, "Вечер", "evening"], [23.0, "Ночь", "night"]]:
		state.apartment_minutes = entry[0] * 60.0
		await frames()
		check(room.period_label.text.ends_with("  " + entry[1]) and room.period_label.text.strip_edges() != entry[1],
			"day period with icon " + entry[1])
		await snapshot("04-" + entry[2])
	state.apartment_minutes = 1439.95
	await create_timer(0.12).timeout
	check(state.apartment_minutes < 1.0 and room.clock_label.text == "00:00", "clock wraps at midnight")
	state.apartment_minutes = before_periods
	await snapshot("04-workspace")
	var sit := InputEventAction.new()
	sit.action = "interact"
	sit.pressed = true
	Input.parse_input_event(sit)
	while room.overlay.is_empty():
		await process_frame
	await _snapshot_pose("sit", 5)
	sit = InputEventAction.new()
	sit.action = "interact"
	Input.parse_input_event(sit)
	await create_timer(0.55).timeout
	await snapshot("05-desktop")
	await open_browser_site()
	await press("Orders")
	await snapshot("06-orders")
	await press("Order_mountains")
	await press("AcceptOrder")
	await action("pause_game")
	await create_timer(0.40).timeout
	await approach("artist_easel")
	await snapshot("07-easel")
	key(KEY_F, true)
	await frames(2)
	key(KEY_F, false)
	await create_timer(0.27).timeout
	check(room.desktop.page == "portfolio" and room.desktop.visible and room.workbench.visible,
		"F opens the portfolio from the easel with the room behind it")
	await snapshot("07b-portfolio")
	await action("pause_game")
	await create_timer(0.30).timeout
	await action("interact")
	await create_timer(0.45).timeout
	await press("Paint_mountains")
	check(room.clock_panel.is_visible_in_tree(), "clock stays visible beside the drawing area")
	var easel_portrait := room.desktop.find_child("EaselPortrait", true, false) as Control
	check(is_instance_valid(easel_portrait) and easel_portrait.is_visible_in_tree()
		and easel_portrait.get_parent().get_parent() is VBoxContainer
		and root.get_visible_rect().encloses(easel_portrait.get_global_rect()),
		"easel shows the last authored thought and an unclipped portrait")
	var clock_rect: Rect2 = room.clock_panel.get_global_rect()
	var canvas_rect: Rect2 = room.desktop.editor.get_global_rect()
	check(not canvas_rect.intersects(clock_rect), "clock sits outside the interactive canvas")
	await snapshot("08-drawing")
	check(room.desktop.editor.size.x > root.get_visible_rect().size.x * 0.63, "canvas owns most of the viewport width")
	state.settings.reduced_motion = true
	await finish_art("mountains", false)
	state.settings.reduced_motion = false
	await create_timer(0.66).timeout
	await snapshot("09-finished")
	await approach("artist_computer")
	await action("interact")
	await create_timer(0.55).timeout
	await open_browser_site()
	await press("Orders")
	await press("Order_mountains")
	await press("SubmitOrder")
	await press("ReadApproval")
	check(state.artist_order("mountains").status == "APPROVED", "painted work submitted and approved")
	await press("IssueArtistPayment")
	while wallet.busy or room.desktop.busy:
		await process_frame
	check(wallet.status == "unconfigured" and state.artist_order("mountains").status == "APPROVED",
		"offline payment request never advances the order")
	await action("pause_game")
	await create_timer(0.55).timeout
	check(room.overlay.is_empty() and room.player.controls_enabled and room.player.is_visible_in_tree(),
		"standing transition returns movement and world visibility")
	await action("phone")
	await create_timer(0.45).timeout
	await snapshot("10-phone")
	await press("Tab_privacy")
	await snapshot("11-privacy")
	await action("pause_game")
	await action("pause_game")
	check(room.overlay == "pause", "opens pause from the apartment")
	var saved_time: float = state.apartment_minutes
	await create_timer(0.12).timeout
	check(is_equal_approx(saved_time, float(state.apartment_minutes)), "pause freezes apartment time")
	check(state.save_game() and state.load_game() and is_equal_approx(saved_time, float(state.apartment_minutes)),
		"fictional time survives saving and loading")
	state.update_setting("volume", 0.0)
	check(AudioServer.is_bus_mute(0), "zero game volume mutes the master bus")
	state.update_setting("volume", 0.8)
	check(not AudioServer.is_bus_mute(0), "restoring game volume unmutes the master bus")
	state.update_setting("music_volume", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music"))
		and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "music can be muted independently")
	state.update_setting("effects_volume", 0.0)
	state.update_setting("music_volume", 0.5)
	state.update_setting("show_controls", false)
	state.settings.effects_volume = 1.0
	state.settings.music_volume = 1.0
	state.settings.show_controls = true
	state.load_settings()
	check(is_equal_approx(state.settings.music_volume, 0.5) and is_zero_approx(state.settings.effects_volume)
		and not state.settings.show_controls, "audio and controls preferences survive settings reload")
	check(AudioServer.get_driver_name() != "Dummy" and room.score.playing, "apartment soundtrack plays on the native audio driver")
	state.update_setting("fullscreen", true)
	await create_timer(0.5).timeout
	check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "fullscreen settings apply on Windows")
	await snapshot("12-fullscreen-pause")
	state.update_setting("fullscreen", false)
	await create_timer(0.3).timeout
	check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "windowed settings apply on Windows")
	await action("pause_game")
	await approach("hall_door")
	await action("interact")
	await approach("door")
	await action("interact")
	check(room.dialogue.actions.get_child_count() == 2, "chapter ending is available after the apartment tasks")
	if room.dialogue.actions.get_child_count() > 0:
		room.dialogue.actions.get_child(0).pressed.emit()
	await frames()
	check(room.episode.visible and state.has_flag("episode_completed")
		and state.artist_order("mountains").status == "APPROVED",
		"first chapter ends offline with the approved illustration retained")
	await snapshot("13-chapter-end")
	# Let AudioServer drain the room's looping buses before ending the test process.
	room.queue_free()
	await create_timer(0.15).timeout
	print("VISUAL_FAILURES=", failures)
	quit(0 if failures == 0 else 1)
