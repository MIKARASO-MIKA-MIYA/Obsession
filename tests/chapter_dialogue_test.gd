extends SceneTree

var failures := 0
var state: Node


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, description: String) -> void:
	print("PASS " if value else "FAIL ", description)
	if not value:
		failures += 1


func frames(amount: int = 6) -> void:
	for i in amount:
		await process_frame


func _run() -> void:
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		quit(2)
		return
	state = root.get_node("GameState")
	state.settings.reduced_motion = true
	state.begin_new_game()
	state.complete_intro()
	state.apartment_room = "workroom"
	state.player_x = 740.0
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await scene_changed
	await frames()
	var room := current_scene
	room._set_overlay("computer")
	check(state.artist_transition("mountains", "ACCEPTED"), "accept the first commission")
	await frames()
	check(not room.story_panel.visible and "order_accepted" in room.story_queue, "first line waits until leaving computer")
	check(state.has_flag("story_pending_order_accepted") and state.load_game(), "unseen accepted line is persisted")
	room.story_queue.clear()
	state.restore_story_events()
	check("order_accepted" in room.story_queue, "unseen line returns after reload")
	room.close_overlay()
	await frames()
	check(room.story_panel.visible and room.story_label.text == "Давно не рисовал я, а тут заказ... Надо же.", "Dareks first commission line")
	check(room.player.controls_enabled and room.overlay.is_empty(), "thought is nonblocking")
	await snapshot("first-commission")
	room._dismiss_story()
	state.request_story("order_accepted")
	await frames()
	check(not room.story_panel.visible and state.has_flag("story_seen_order_accepted"), "first line cannot replay")
	room._set_overlay("computer")
	check(state.artist_transition("city", "ACCEPTED"), "accept the next urgent commission")
	await frames()
	check(not room.story_panel.visible and "order_accepted_urgent" in room.story_queue, "urgent line waits for room")
	room.close_overlay()
	await frames()
	check(room.story_label.text == "Ну что ж, начнём творить...", "Dareks urgent commission line")
	await snapshot("urgent-commission")
	room._dismiss_story()
	check(state.save_game() and state.load_game() and state.has_flag("story_seen_order_accepted_urgent"), "read thoughts persist on reload")
	check(not state.has_flag("story_seen_payment_received"), "no payment reaction without a confirmed transaction")
	print("CHAPTER_DIALOGUE failures=", failures)
	quit(0 if failures == 0 else 1)


func snapshot(name: String) -> void:
	var directory := OS.get_environment("ZBW_SCREENSHOT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(directory.path_join(name + ".png")) == OK, "capture " + name)
