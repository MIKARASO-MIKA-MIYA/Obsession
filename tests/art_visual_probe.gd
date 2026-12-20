extends "res://tests/artist_flow_test.gd"

func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	phase = "layout"
	screenshots = OS.get_environment("ZBW_SCREENSHOT_DIR")
	state.settings.reduced_motion = false
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames(12)
	current_scene.new_game_button.pressed.emit()
	await frames()
	var skip := InputEventKey.new()
	skip.keycode = KEY_ESCAPE
	skip.pressed = true
	Input.parse_input_event(skip)
	await create_timer(1.75).timeout
	room = current_scene
	await snapshot("01-character-and-apartment")
	Input.action_press("move_right")
	for index in 10:
		await create_timer(0.075).timeout
		await snapshot("walk-%02d" % index)
		print("WALK_SAMPLE index=", index, " x=", snappedf(room.player.position.x, 0.1), " frame_rect=", room.player.walk_sprite.region_rect, " state=", room.player.animation_state)
	Input.action_release("move_right")
	await create_timer(0.25).timeout
	await snapshot("02-stop")
	await approach("hall_door")
	await action("interact")
	await snapshot("03-hallway")
	await approach("workroom_door")
	await action("interact")
	await approach("artist_computer")
	await snapshot("04-workspace")
	var sit := InputEventAction.new()
	sit.action = "interact"
	sit.pressed = true
	Input.parse_input_event(sit)
	while room.overlay.is_empty():
		await process_frame
	await RenderingServer.frame_post_draw
	var seated_frame := root.get_texture().get_image()
	check(seated_frame.save_png(screenshots.path_join("04b-sitting-transition.png")) == OK, "capture seating before the computer covers it")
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
	await action("interact")
	await create_timer(0.45).timeout
	await press("Paint_mountains")
	await snapshot("08-drawing")
	state.settings.reduced_motion = true
	await finish_art("mountains", false)
	state.settings.reduced_motion = false
	await create_timer(0.66).timeout
	await snapshot("09-finished")
	await approach("artist_computer")
	await action("interact")
	await create_timer(0.55).timeout
	await press("StartMenu")
	await press("StartApp_art")
	check(room.desktop.pc.find_child("Gallery_mountains", true, false) != null, "desktop gallery contains the completed painting")
	await press("Gallery_mountains")
	await snapshot("09a-desktop-gallery")
	room.desktop.pc.windows.art.find_child("CloseWindow", true, false).pressed.emit()
	await frames()
	await open_browser_site()
	await press("Orders")
	await press("Order_mountains")
	await snapshot("09b-handoff")
	await press("Portfolio")
	await snapshot("09c-portfolio")
	await press("Portfolio_mountains")
	await press("SubmitOrder")
	await press("ArtistMessages")
	await press("Message_mountains")
	await snapshot("09d-conversation")
	await press("ReadApproval")
	await press("ConversationOrder")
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
	await press("PrivacyRole2")
	await press("TogglePublicEvidence")
	await snapshot("11b-public-testnet")
	print("VISUAL_FAILURES=", failures)
	quit(0 if failures == 0 else 1)
