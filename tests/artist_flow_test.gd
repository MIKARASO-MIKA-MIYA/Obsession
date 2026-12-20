extends SceneTree

const Catalog = preload("res://scripts/artist/catalog.gd")

var state: Node
var wallet: Node
var room: Node
var screenshots := ""
var failures := 0
var phase := ""
var pointer_position := Vector2.ZERO


func _initialize() -> void:
	call_deferred("_run")


func frames(count: int = 4) -> void:
	for _i in count:
		await process_frame


func check(test: bool, message: String) -> void:
	print("PASS " if test else "FAIL ", message)
	if not test:
		failures += 1


func snapshot(name: String) -> void:
	if screenshots.is_empty():
		return
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(screenshots.path_join(name + ".png")) == OK,
		"capture " + name)


func action(name: String) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	Input.parse_input_event(event)
	await frames()
	event = InputEventAction.new()
	event.action = name
	Input.parse_input_event(event)
	await frames()


func press(id: String) -> void:
	if id.begins_with("Tab_") and room.phone.section != "home":
		await press("PhoneHome")
	var button := room.find_child(id, true, false) as Button
	if button == null or not button.is_visible_in_tree() or button.disabled:
		check(false, "button unavailable " + id)
		return
	button.pressed.emit()
	await frames()


func approach(id: String) -> void:
	for object in room.items:
		if object.config.id != id:
			continue
		var x := float(object.config.interaction_x)
		var action_name := "move_right" if x > room.player.position.x else "move_left"
		var limit := Time.get_ticks_msec() + 6500
		while absf(room.player.position.x - x) > 12 and Time.get_ticks_msec() < limit:
			var distance := x - float(room.player.position.x)
			var toward_target := "move_right" if distance > 0 else "move_left"
			if toward_target != action_name:
				Input.action_release(action_name)
				action_name = toward_target
			# A slow frame can move more than the entire 24 px acceptance interval.
			# Taper the simulated input near the target and steer back after overshoot.
			Input.action_press(action_name, minf(1.0, absf(distance) / 40.0))
			await process_frame
		Input.action_release(action_name)
		await frames()
		check(room.nearest == object and absf(room.player.position.x - x) <= 12, "walk to " + id)
		return
	check(false, "interaction missing " + id)


func start_chapter() -> void:
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames()
	if phase in ["live_prepare", "functional", "layout", "final_prepare", "public_privacy"]:
		current_scene.new_game_button.pressed.emit()
		await frames()
		var skip := InputEventKey.new()
		skip.keycode = KEY_ESCAPE
		skip.pressed = true
		Input.parse_input_event(skip)
		await frames(10)
		room = current_scene
		await snapshot("01-apartment")
		if phase == "public_privacy":
			return
		await approach("hall_door")
		await action("interact")
		await approach("workroom_door")
		await action("interact")
	else:
		current_scene.continue_button.pressed.emit()
		await frames()
		room = current_scene


func open_pc() -> void:
	await approach("artist_computer")
	await snapshot("02-workspace")
	await action("interact")
	check(room.overlay == "computer" and not room.player.controls_enabled and room.workbench.seated.visible,
		"hero sits and desktop locks movement")
	await snapshot("03-desktop")
	await open_browser_site()


func open_browser_site() -> void:
	await press("PinnedBrowser")
	if not room.desktop.pc.browser.current_page().begins_with("obsidian/"):
		await snapshot("03b-browser")
		await press("SiteShortcut")


func accept_at_pc(id: String) -> void:
	await press("Orders")
	await snapshot("04-orders")
	await press("Order_" + id)
	await press("AcceptOrder")
	check(state.artist_order(id).status == "ACCEPTED" and room.desktop.editor == null,
		"accepted without opening editor")
	check(room.desktop.find_child("StartDrawing", true, false) == null, "PC does not offer drawing")
	await action("pause_game")
	check(room.overlay == "" and room.player.controls_enabled and room.player.visible, "Esc stands up and unlocks walking")


func open_easel(id: String) -> void:
	await approach("artist_easel")
	await action("interact")
	check(room.overlay == "easel" and not room.player.controls_enabled, "easel locks movement separately")
	await press("Paint_" + id)
	check(state.artist_order(id).status == "DRAWING", "starts drawing at easel")


func pointer(canvas: Control, point: Vector2, kind: String) -> void:
	if is_instance_valid(canvas):
		pointer_position = canvas.get_global_transform_with_canvas() \
			* (canvas._paper_origin() + point * canvas._paper_scale())
	# Dispatch in viewport coordinates so native desktop mouse events do not
	# merge with the fixture's generated brush movements before GUI hit testing.
	if kind == "move":
		var move := InputEventMouseMotion.new()
		move.position = pointer_position
		move.global_position = pointer_position
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(move, true)
	else:
		var click := InputEventMouseButton.new()
		click.position = pointer_position
		click.global_position = pointer_position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = kind == "down"
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if click.pressed else 0
		root.push_input(click, true)
	await frames(2)


func finish_art(id: String, test_slip: bool) -> void:
	var canvas: Control = room.desktop.editor
	for group_index in Catalog.PATHS[id].size():
		var group: Array = Catalog.PATHS[id][group_index]
		var anchor := Vector2(group[0][0], group[0][1])
		await pointer(canvas, anchor, "down")
		if test_slip and canvas.group == 0:
			await pointer(canvas, Vector2(790, 430), "move")
			check(canvas.point == 1, "inaccurate sweep cannot skip anchors")
			await pointer(canvas, anchor, "up")
			await pointer(canvas, anchor, "down")
		for i in range(1, group.size()):
			var p := Vector2(group[i][0], group[i][1])
			var previous := Vector2(group[i - 1][0], group[i - 1][1])
			# Use a continuous sweep, as a mouse does on the actual canvas.
			await pointer(canvas, previous.lerp(p, 0.5), "move")
			await pointer(canvas, p, "move")
			if is_instance_valid(canvas) and (canvas.group < group_index or (canvas.group == group_index and canvas.point <= i)):
				print("TRACE missed anchor ", id, " group=", canvas.group, " point=", canvas.point, " expected=", i + 1, " cursor=", canvas.cursor, " target=", p)
		await pointer(canvas, Vector2(group[-1][0], group[-1][1]), "up")
		if canvas != null and is_instance_valid(canvas) and canvas.group == 1:
			await snapshot("06-partial-" + id)
	await frames()
	check(state.artist_order(id).status == "COMPLETED" and room.overlay == "" and room.player.controls_enabled
		and is_instance_valid(room.workbench.finished_art), "finished work displayed on easel and player walks")
	await snapshot("07-finished-room-" + id)


func check_layout() -> void:
	var expected := OS.get_environment("ZBW_ARTIST_RESOLUTION")
	if not expected.is_empty():
		var actual := "%dx%d" % [root.size.x, root.size.y]
		print("DISPLAY=", actual, " REQUESTED=", expected)
		check(actual == expected, "window size")
	var panel: Control = room.desktop
	check(panel.size.x >= 1280 and panel.size.y >= 720, "fullscreen layout has design dimensions")


func prepare(create_request: bool = true) -> void:
	await open_pc()
	check_layout()
	await accept_at_pc("mountains")
	await open_easel("mountains")
	await snapshot("05-drawing-normal")
	check(not room.desktop.editor.timed, "untimed landscape")
	await finish_art("mountains", true)
	await submit_art("mountains", true)
	if not create_request:
		return
	await press("IssueArtistPayment")
	while wallet.busy or room.desktop.busy:
		await process_frame
	var order: Dictionary = state.artist_order("mountains")
	var request: Dictionary = wallet.receipt_request(order.request_id)
	check(order.status == "PAYMENT_PENDING" and request.has("address") and request.amount_zat == 100000,
		"real request issued after approval")
	if request.has("address"):
		var path := OS.get_environment("ZBW_TEST_DATA_DIR").path_join("artist_public.json")
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"request_id": order.request_id, "address": request.address,
			"amount_zat": request.amount_zat}))
		file.close()
	await snapshot("10-payment-pending")


func submit_art(id: String, capture_handoff: bool = false) -> void:
	await open_pc()
	await press("Orders")
	await press("Order_" + id)
	if capture_handoff:
		await snapshot("08-finished-preview")
	await press("SubmitOrder")
	check(state.artist_order(id).status == "SUBMITTED", "artist explicitly submits " + id)
	if capture_handoff:
		await snapshot("09-submitted")
	await press("ReadApproval")
	check(state.artist_order(id).status == "APPROVED", "client approval read " + id)


func functional() -> void:
	await open_pc()
	check_layout()
	await accept_at_pc("city")
	await open_easel("city")
	await create_timer(0.7).timeout
	check(not room.desktop.editor.started and room.desktop.editor.seconds == 60.0, "timer waits for first brush")
	await snapshot("05-drawing-urgent")
	await finish_art("city", false)
	if state.artist_order("city").status != "COMPLETED":
		return
	await submit_art("city")
	await action("pause_game")
	await open_pc()
	await accept_at_pc("emotion")
	await open_easel("emotion")
	var canvas: Control = room.desktop.editor
	if canvas == null:
		check(false, "urgent editor available")
		return
	var first: Array = Catalog.PATHS.emotion[0][0]
	var origin := Vector2(first[0], first[1])
	var second: Array = Catalog.PATHS.emotion[0][1]
	var stroke := origin.lerp(Vector2(second[0], second[1]), 0.20)
	await pointer(canvas, origin, "down")
	check(not canvas.started, "a stationary click does not start the timer")
	await pointer(canvas, stroke, "move")
	await pointer(canvas, stroke, "up")
	check(canvas.started and canvas.seconds <= 45.0, "urgent timer started")
	await create_timer(46).timeout
	check(state.artist_order("emotion").status == "FAILED", "urgent order expires in real time")
	await press("Paint_emotion")
	check(room.desktop.editor.point == 0 and not room.desktop.editor.started, "retry resets only failed attempt")
	await finish_art("emotion", false)
	if state.artist_order("emotion").status == "COMPLETED":
		await submit_art("emotion")


func payment() -> void:
	var before: Dictionary = state.artist_order("mountains")
	await action("phone")
	await press("Tab_zcash")
	while wallet.busy:
		await process_frame
	if phase == "live_replay":
		check(before.status == "PAID", "paid order survives fresh process")
	else:
		check(before.status == "PAYMENT_PENDING", "waiting payment survives fresh process")
	var block_save := OS.get_environment("ZBW_TEST_DATA_DIR").path_join("progress.json.tmp")
	if phase == "live_interrupt":
		check(DirAccess.make_dir_absolute(block_save) == OK, "block game save only")
	if phase != "live_replay":
		await press("CheckArtist_mountains")
		while wallet.busy or room.phone.apps.busy:
			await process_frame
	var order: Dictionary = state.artist_order("mountains")
	var receipt: Dictionary = wallet.receipt_request(order.request_id)
	print("ORDER=", order.status, " RECEIPT=", receipt.status, " TXID=", receipt.get("txid", ""),
		" UI=", room.phone.apps.wallet_note)
	match phase:
		"live_pending":
			check(receipt.status == "pending" and not receipt.txid.is_empty() and order.status == "PAYMENT_PENDING",
				"find existing transfer without supplied TXID; no early credit")
			await snapshot("11-transfer-waiting")
		"live_interrupt":
			check(receipt.status == "confirmed" and order.status == "PAYMENT_PENDING",
				"wallet journal committed before interrupted game save")
			check(DirAccess.remove_absolute(block_save) == OK, "removed injected save obstacle")
		"live_replay":
			check(receipt.status == "confirmed" and order.status == "PAID" and order.txid == receipt.txid,
				"Continue recovers payment and cannot accept same order again")
			check(not state.artist_transition("mountains", "ACCEPTED"), "reject reaccept")
			await press("RefreshHistory")
			while wallet.busy or room.phone.apps.busy:
				await process_frame
			var history: Dictionary = room.phone.apps.history
			check(history.status == "available" and history.receipts.any(func(r): return r.txid == order.txid),
				"real wallet history contains payout")
			await snapshot("12-paid-wallet")
			await press("Tab_work")
			check(room.phone.find_child("Tab_work", true, false).text.contains("1"), "phone shows paid notification count")
			await snapshot("13-phone-notification")
			await press("Tab_privacy")
			await press("ToggleObserver")
			await press("ToggleObserver")
			await snapshot("14-privacy")


func final_prepare() -> void:
	for id in Catalog.ORDERS:
		await open_pc()
		await accept_at_pc(id)
		await open_easel(id)
		await finish_art(id, id == "mountains")
		if state.artist_order(id).status != "COMPLETED":
			return
		await open_pc()
		await press("Orders")
		await press("Order_" + id)
		await press("SubmitOrder")
		await press("ReadApproval")
		await press("IssueArtistPayment")
		while wallet.busy or room.desktop.busy:
			await process_frame
		var order: Dictionary = state.artist_order(id)
		var request: Dictionary = wallet.receipt_request(order.request_id)
		check(order.status == "PAYMENT_PENDING" and request.has("address")
			and request.amount_zat == int(Catalog.ORDERS[id].amount), "fresh request " + id)
		if not request.has("address"):
			return
		var file := FileAccess.open(OS.get_environment("ZBW_TEST_DATA_DIR").path_join("pay-" + id + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"request_id": order.request_id, "address": request.address,
			"amount_zat": request.amount_zat}))
		file.close()
		await action("pause_game")


func final_paid() -> void:
	await action("phone")
	await press("Tab_zcash")
	while wallet.busy:
		await process_frame
	for id in Catalog.ORDERS:
		var before: Dictionary = state.artist_order(id)
		if phase == "final_replay":
			check(before.status == "PAID", "paid persisted " + id)
		else:
			check(before.status in ["PAYMENT_PENDING", "PAID"], "wallet request persisted " + id)
		var selection := room.phone.find_child("SelectArtist_" + id, true, false) as Button
		if selection and not selection.disabled:
			await press("SelectArtist_" + id)
		if phase == "final_paid" and before.status == "PAYMENT_PENDING":
			for attempt in 8:
				await press("CheckArtist_" + id)
				while wallet.busy or room.phone.apps.busy:
					await process_frame
				if state.artist_order(id).status == "PAID":
					break
				print("READ-ONLY RETRY ", id, " ", attempt, " ", wallet.status, " ", room.phone.apps.wallet_note)
				await create_timer(3.0).timeout
		var order: Dictionary = state.artist_order(id)
		var receipt: Dictionary = wallet.receipt_request(order.request_id)
		check(order.status == "PAID" and receipt.status == "confirmed" and order.get("txid") == receipt.get("txid"),
			"paid " + id + " " + str(order.get("txid", "")))
		check(not state.artist_transition(id, "ACCEPTED"), "cannot retry paid order " + id)
	await press("RefreshHistory")
	while wallet.busy or room.phone.apps.busy:
		await process_frame
	var entries: Array = room.phone.apps.history.get("receipts", [])
	for id in Catalog.ORDERS:
		var order: Dictionary = state.artist_order(id)
		check(entries.any(func(entry): return entry.txid == order.get("txid") and entry.confirmations >= 10),
			"confirmed history " + id)
	await snapshot("wallet-three-paid")
	await press("Tab_work")
	check(room.phone.find_child("Tab_work", true, false).text.contains("3"), "phone notifies three payouts")
	await snapshot("work-three-paid")
	await press("Tab_privacy")
	await press("PrivacyRole2")
	await press("PrivacyLive_mountains")
	while wallet.busy or room.phone.apps.busy:
		await process_frame
	check(room.phone.apps.privacy_receipt.get("status") == "confirmed",
		"live facts and public-only description remain separate")
	await snapshot("privacy-live-facts")
	await press("TogglePublicEvidence")
	var transparent: Dictionary = room.phone.apps.public_examples.transparent
	var shielded: Dictionary = room.phone.apps.public_examples.shielded
	check(not transparent.inputs.is_empty() and not transparent.outputs.is_empty()
		and shielded.inputs.is_empty() and shielded.outputs.is_empty() and shielded.hasIronwood,
		"public snapshots distinguish transparent fields from absent shielded fields")
	check(room.phone.find_child("PublicSource_transparent", true, false) != null
		and room.phone.find_child("PublicSource_shielded", true, false) != null, "public source links visible")
	await snapshot("privacy-public-snapshot")


func _run() -> void:
	phase = OS.get_environment("ZBW_ARTIST_PHASE")
	screenshots = OS.get_environment("ZBW_SCREENSHOT_DIR")
	if phase.is_empty() or OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		quit(2)
		return
	state = root.get_node("GameState")
	state.settings.reduced_motion = true
	if OS.get_environment("ZBW_ARTIST_RESOLUTION") == "1920x1080" and DisplayServer.get_name() != "headless":
		state.update_setting("fullscreen", true)
	wallet = root.get_node("WalletAdapter")
	await start_chapter()
	if room == null or room.scene_file_path != "res://scenes/locations/apartment.tscn":
		check(false, "chapter opens in the apartment")
		quit(1)
		return
	if phase == "final_prepare":
		await final_prepare()
	elif phase in ["final_paid", "final_replay"]:
		await final_paid()
	elif phase == "public_privacy":
		await action("phone")
		await press("Tab_privacy")
		await press("PrivacyRole2")
		await snapshot("privacy-comparison")
		await press("TogglePublicEvidence")
		await snapshot("privacy-public-transparent")
		var source := room.phone.find_child("PublicSource_shielded", true, false) as Control
		check(source != null, "public shielded transaction shown without connecting wallet")
		if source:
			room.phone.scroll.ensure_control_visible(source)
			await snapshot("privacy-public-shielded")
	elif phase == "live_prepare":
		await prepare()
	elif phase == "functional":
		await functional()
	elif phase == "layout":
		await prepare(false)
	else:
		await payment()
	print("PHASE=", phase, " FAILURES=", failures)
	quit(0 if failures == 0 else 1)
