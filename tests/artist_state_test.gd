extends SceneTree

var failures := 0
var state: Node


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ", title)
	if not ok:
		failures += 1


func _run() -> void:
	var directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if directory.is_empty():
		quit(2)
		return
	state = root.get_node("GameState")
	state.settings.reduced_motion = true
	for version in [1, 2]:
		var old_save := FileAccess.open(directory.path_join("progress.json"), FileAccess.WRITE)
		old_save.store_string(JSON.stringify({"version": version, "location": "apartment",
			"apartment_room": "workroom", "flags": {"rent_notice_read": true}, "player_x": 740, "game_cash": 3}))
		old_save.close()
		check(state.load_game() and state.artist_orders.is_empty() and state.game_cash == 3,
			"legacy version %d retains previous state" % version)
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	for _i in 4:
		await process_frame
	var room := current_scene
	room.dialogue.conversations["order_accepted"] = {"start": "hook", "nodes": {
		"hook": {"speaker": "Test", "text": "Author fixture"}}}
	room._set_overlay("computer")
	check(state.artist_transition("mountains", "ACCEPTED"), "accept once")
	check(not state.artist_transition("mountains", "ACCEPTED"), "reject repeated acceptance")
	check(not state.artist_transition("mountains", "SUBMITTED"), "reject premature submit")
	var unpaid: Dictionary = await state.issue_artist_payment("mountains")
	check(unpaid.get("reason") == "order_not_approved", "reject premature payout")
	await process_frame
	check(room.overlay == "computer" and not room.dialogue.active, "hook waits until screen closes")
	room.close_overlay()
	await process_frame
	await process_frame
	check(room.dialogue.active and room.dialogue.current.text == "Author fixture", "author hook uses existing dialogue")
	room.dialogue.close_dialogue()
	check(state.artist_transition("mountains", "DRAWING"), "begin a stored drawing attempt")
	check(not state.artist_checkpoint("mountains", 4, 0, 0.0, true), "direct checkpoint cannot skip anchors")
	check(state.artist_checkpoint("mountains", 0, 1, 0.0, false) \
		and state.artist_checkpoint("mountains", 0, 2, 0.0, true), "save partial strokes")
	state.artist_orders.clear()
	check(state.load_game() and state.artist_order("mountains").group == 0 \
		and state.artist_order("mountains").point == 2, "restore partial stroke anchors")
	quit(0 if failures == 0 else 1)
