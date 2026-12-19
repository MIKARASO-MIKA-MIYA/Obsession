extends SceneTree

var state: Node
var wallet: Node
var room: Node
var failures := 0
var pictures := ""


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, title: String) -> void:
	print("PASS " if condition else "FAIL ", title)
	if not condition:
		failures += 1


func frames() -> void:
	for _i in 4:
		await process_frame


func press(control: Button) -> void:
	if control == null or control.disabled:
		check(false, "expected enabled control")
		return
	control.pressed.emit()
	await frames()


func action(id: String) -> void:
	var event := InputEventAction.new()
	event.action = id
	event.pressed = true
	Input.parse_input_event(event)
	await frames()
	event = InputEventAction.new()
	event.action = id
	Input.parse_input_event(event)
	await frames()


func item(id: String) -> void:
	for object in room.items:
		if object.config.id == id:
			room.player.position.x = float(object.config.interaction_x)
			await frames()
			await action("interact")
			return
	check(false, "missing interaction " + id)


func button(id: String) -> Button:
	return room.phone.find_child(id, true, false) as Button


func snap(title: String) -> void:
	if pictures.is_empty():
		return
	await frames()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(pictures.path_join(title + ".png")) == OK, "capture " + title)


func settled() -> void:
	while wallet.busy or room.phone.apps.busy:
		await process_frame


func scenario(phase: String, profile: String) -> void:
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames()
	if phase in ["prepare", "offline"]:
		await press(current_scene.new_game_button)
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = true
		Input.parse_input_event(event)
		await frames()
		room = current_scene
		await item("hall_door")
		await item("rent")
		await action("interact")
		await press(room.dialogue.actions.get_child(0))
		await action("interact")
		await snap("01-world")
		await action("phone")
		await snap("02-phone")
		await press(button("Tab_work"))
		await press(button("AcceptWork"))
		await snap("03-work")
		await action("phone")
		await item("workroom_door")
		await item("desk")
		await action("interact")
		await action("interact")
		check(state.work.get("reviewed", false), "desk inspection completes job")
		await action("phone")
		if room.phone.section != "work":
			await press(button("Tab_work"))
		await press(button("IssueWorkAddress"))
		await settled()
		var request: Dictionary = wallet.receipt_request(state.work.request_id)
		if phase == "offline":
			check(wallet.status == "unconfigured" and not request.has("address") \
				and state.game_cash == 0 and not state.work.rewarded,
				"offline job stays recoverable without an address or reward")
			await press(button("Tab_privacy"))
			check(button("ToggleObserver") != null, "privacy model works without RPC")
			return
		check(request.has("address") and request.status == "pending" and state.game_cash == 0,
			"new live request pending with no reward")
		if not request.has("address"):
			print("WALLET ", wallet.status, " ", wallet.detail)
			return
		var file := FileAccess.open(profile.path_join("receive.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(request.address))
		file.close()
		await press(button("OpenWorkWallet"))
		await settled()
		await snap("04-wallet-pending")
		await press(button("Tab_privacy"))
		await snap("05-privacy-shielded")
		await press(button("ToggleTransactionType"))
		await press(button("ToggleObserver"))
		await press(button("ToggleObserver"))
		await snap("06-privacy-transparent")
		return

	await press(current_scene.continue_button)
	room = current_scene
	await action("phone")
	await press(button("Tab_zcash"))
	await settled()
	var txid := OS.get_environment("ZBW_TEST_RECEIPT_TXID")
	if phase in ["observe", "interrupt"]:
		var request: Dictionary = wallet.receipt_request(state.work.request_id)
		check(request.status == "pending" and state.game_cash == 0, "unrewarded before verification")
		var tx_input: LineEdit = room.phone.find_child("ReceiptTxid", true, false)
		if tx_input == null:
			check(false, "receipt field")
			return
		tx_input.text = txid
		var blocked_path := profile.path_join("progress.json.tmp")
		if phase == "interrupt":
			check(DirAccess.make_dir_absolute(blocked_path) == OK, "inject save interruption")
		await press(button("VerifyReceipt"))
		await settled()
		request = wallet.receipt_request(state.work.request_id)
		if phase == "interrupt":
			check(request.status == "confirmed" and not state.work.rewarded and state.game_cash == 0,
				"ledger committed while gameplay save failed")
			check(DirAccess.remove_absolute(blocked_path) == OK, "remove interruption")
			return
		check(request.status == "pending" and request.txid == txid and state.game_cash == 0,
			"live incoming transaction awaits confirmations")
		await snap("07-payment-awaiting-confirmations")
		return

	check(state.work.get("rewarded", false) and state.game_cash == 1 and state.work.get("txid") == txid,
		"Continue restores confirmed reward exactly once")
	await press(button("RefreshHistory"))
	await settled()
	await snap("08-wallet-confirmed")
	await press(button("Tab_work"))
	check((button("ShareReference") != null) == (phase != "replay"),
		"employer response opens once and choice stays finalized")
	await snap("09-event-opened")
	if phase != "replay":
		await press(button("ShareReference"))
	check(state.work.decision == "reference" and state.game_cash == 1,
		"privacy choice changes response without crediting again")
	await snap("10-digital-exposure")


func _run() -> void:
	var profile := OS.get_environment("ZBW_TEST_DATA_DIR")
	var phase := OS.get_environment("ZBW_TEST_WORK_PHASE")
	if profile.is_empty() or phase not in ["prepare", "offline", "observe", "interrupt", "recover", "replay"]:
		quit(2)
		return
	pictures = OS.get_environment("ZBW_SCREENSHOT_DIR")
	state = root.get_node("GameState")
	state.settings.reduced_motion = true
	wallet = root.get_node("WalletAdapter")
	await scenario(phase, profile)
	print("PHASE=", phase, " FAILURES=", failures)
	quit(0 if failures == 0 else 1)
