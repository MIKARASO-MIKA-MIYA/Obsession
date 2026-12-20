extends SceneTree

const ADDRESS := "utest1aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const OTHER_ADDRESS := "utest1bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const TXID := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const OTHER_TXID := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const ORDER := "mountains"
const REQUEST := "art-mountains-11111111111111111111111111111111"
const OTHER_REQUEST := "art-city-22222222222222222222222222222222"
const LEDGER := "testnet_receipts.json"

var failures := 0
var state: Node
var profile_root: String


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	print("PASS " if value else "FAIL ", label)
	if not value:
		failures += 1


func frames(count: int = 5) -> void:
	for _index in count:
		await process_frame


func receipt(changes: Dictionary = {}) -> Dictionary:
	return {"status": "confirmed", "address": ADDRESS, "amount_zat": 100000,
		"min_confirmations": 10, "txid": TXID}.merged(changes, true)


func create_slot(name: String, status: String, options: Dictionary = {}) -> void:
	state.storage_directory = profile_root.path_join(name)
	state.begin_new_game()
	state.complete_intro()
	state.settings.reduced_motion = true
	state.apartment_room = "hallway"
	state.player_x = 1933.0
	state.apartment_minutes = 1084.5
	state.flags.merge({"rent_notice_read": true, "refrigerator_checked": true,
		"rent_resolve_choice": true, "episode_completed": options.get("early", false)}, true)
	if status != "AVAILABLE":
		var order: Dictionary = {"request_id": REQUEST, "status": status}
		state.artist_orders[ORDER] = order.merged(options.get("order", {}), true)
	state.artist_orders.merge(options.get("additional_orders", {}), true)
	state.update_setting("music_volume", 0.37)
	check(state.save_game(), name + " saved fixture")
	if options.has("journal"):
		var file := FileAccess.open(state.storage_directory.path_join(LEDGER), FileAccess.WRITE)
		check(file != null, name + " opened fixture journal")
		if file != null:
			var records: Variant = options.journal
			file.store_string(records if records is String else JSON.stringify({"version": 1, "requests": records}))
			file.close()


func continue_slot() -> Node:
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await frames()
	current_scene.continue_button.pressed.emit()
	await frames()
	if current_scene.scene_file_path != "res://scenes/locations/apartment.tscn":
		check(false, "Continue opens apartment")
		return null
	return current_scene


func check_door(room: Node, allowed: bool, scenario: String) -> void:
	if room == null:
		return
	room._interact()
	await frames()
	check(room.dialogue.active, scenario + " opens the real door dialogue")
	check(state.has_flag("apartment_exit_unlocked") == allowed, scenario + " expected door lock")
	if allowed:
		check(room.dialogue.actions.get_child_count() == 2, scenario + " offers exit and stay")
		if room.dialogue.actions.get_child_count() == 2:
			room.dialogue.actions.get_child(0).pressed.emit()
		await frames()
		check(room.episode.visible and state.has_flag("episode_completed"), scenario + " ends chapter")
	else:
		check(room.dialogue.current.get("show_chapter_goal", false)
			and room.dialogue.line_label.text.contains(state.chapter_goal()), scenario + " shows next actionable step")
		state.set_flag("episode_completed")
		check(not room.episode.visible and not state.has_flag("episode_completed"), scenario + " blocks end")
		room.dialogue.actions.get_child(0).pressed.emit()
		check(room.overlay.is_empty() and room.player.controls_enabled, scenario + " returns player control")


func _check_receipt_rejected(name: String, order: Dictionary, journal: Variant) -> void:
	var data := {"order": order}
	if journal != null:
		data.journal = journal
	create_slot(name, "PAID", data)
	var journal_path: String = state.storage_directory.path_join(LEDGER)
	var before := FileAccess.get_file_as_string(journal_path)
	var room: Node = await continue_slot()
	if room == null:
		return
	var saved: Dictionary = state.artist_order(ORDER)
	check(saved.status == "PAYMENT_PENDING" and saved.get("payment_review") == true, name + " enters payment review")
	check(saved.request_id == REQUEST and saved.get("txid") == order.txid, name + " preserves original identifiers")
	check((await state.issue_artist_payment(ORDER)).get("reason") == "receipt_review", name + " cannot issue another payment request")
	check((await state.check_artist_payment(ORDER)).get("status") != "confirmed", name + " cannot report confirmation")
	if room != null and name == "no-receipt":
		room._show_phone()
		room.phone.show_section("zcash", false)
		check(room.phone.find_child("CheckArtist_mountains", true, false) != null, "review can be checked in the phone")
		check(room.phone.find_child("ExportArtist_mountains", true, false) == null, "review cannot export a repeat payout")
		room.close_overlay()
	check(FileAccess.get_file_as_string(journal_path) == before, name + " never replaces wallet data")
	room = await continue_slot()
	check(state.artist_order(ORDER).status == "PAYMENT_PENDING", name + " stays pending on repeat Continue")


func _check_restart() -> void:
	state.storage_directory = profile_root.path_join("restart")
	state.load_settings()
	var room: Node = await continue_slot()
	if room == null:
		return
	var restored: Dictionary = state.artist_order(ORDER)
	check(restored.status == "DRAWING" and restored.group == 0 and restored.point == 1
		and restored.started and is_equal_approx(restored.seconds, 0.0), "legacy unfinished landscape is restored")
	check(state.artist_order("city").status == "COMPLETED", "portfolio state survives migration")
	check(state.has_flag("rent_resolve_choice") and state.has_flag("rent_notice_read"), "rent choice preserved")
	check(state.apartment_minutes >= 1084.5 and state.apartment_minutes < 1084.75,
		"clock resumes from the stored time and ticks during apartment frames")
	check(is_equal_approx(state.settings.music_volume, 0.37), "settings persist on restart")
	check(not state.has_flag("episode_completed") and not room.episode.visible
		and room.player.controls_enabled, "Continue reopens apartment rather than early finale")
	var committed: Variant = JSON.parse_string(FileAccess.get_file_as_string(state.storage_directory.path_join("progress.json")))
	check(committed is Dictionary and committed.flags.get("episode_completed") == false
		and is_equal_approx(committed.apartment_minutes, 1084.5), "migration persists and preserves the exact stored time")
	state.storage_directory = profile_root.path_join("paid")
	var saved_before := FileAccess.get_file_as_string(state.storage_directory.path_join("progress.json"))
	var ledger_before := FileAccess.get_file_as_string(state.storage_directory.path_join(LEDGER))
	room = await continue_slot()
	check(room != null and room.episode.visible and state.artist_order(ORDER).status == "PAID",
		"confirmed paid finale survives fresh process")
	check(state.game_cash == 0 and not state.recover_artist_payment(ORDER),
		"repeat Continue grants no further game reward")
	check(FileAccess.get_file_as_string(state.storage_directory.path_join("progress.json")) == saved_before
		and FileAccess.get_file_as_string(state.storage_directory.path_join(LEDGER)) == ledger_before,
		"repeat Continue does not rewrite the save or receipt")


func _run() -> void:
	profile_root = OS.get_environment("ZBW_TEST_DATA_DIR")
	if profile_root.is_empty():
		quit(2)
		return
	state = root.get_node("GameState")
	if OS.get_environment("STAGE061_MODE") == "restart":
		await _check_restart()
		quit(0 if failures == 0 else 1)
		return
	for status in ["AVAILABLE", "ACCEPTED", "COMPLETED", "SUBMITTED", "APPROVED", "PAYMENT_PENDING"]:
		create_slot(status, status)
		var room: Node = await continue_slot()
		await check_door(room, status in ["APPROVED", "PAYMENT_PENDING"], status)
		if status == "APPROVED":
			check(room.episode.ending.text.contains("ещё не подтверждена"), "offline ending identifies approved unpaid work")
			check((await state.issue_artist_payment(ORDER)).get("status") == "unavailable"
				and state.artist_order(ORDER).status == "APPROVED", "offline issuance does not advance approval")
	OS.set_environment("ZCASH_MIN_CONFIRMATIONS", "3")
	check(state.configured_artist_confirmations() == 3, "isolated demo profile can configure a threshold")
	OS.unset_environment("ZBW_TEST_DATA_DIR")
	check(state.configured_artist_confirmations() == 10, "normal profiles always require ten confirmations")
	OS.set_environment("ZBW_TEST_DATA_DIR", profile_root)
	for invalid in ["", "0", "-2", "2.5", "1001", "bad"]:
		OS.set_environment("ZCASH_MIN_CONFIRMATIONS", invalid)
		check(state.configured_artist_confirmations() == 10, "invalid threshold keeps ten confirmations: " + invalid)
	OS.unset_environment("ZCASH_MIN_CONFIRMATIONS")
	create_slot("demo-threshold", "PAID", {"order": {"txid": TXID, "payment_confirmations": 3},
		"journal": {REQUEST: receipt({"min_confirmations": 3, "confirmations": 3})}})
	await continue_slot()
	check(state.artist_order(ORDER).status == "PAID", "existing demo receipt retains its original threshold")
	create_slot("left-without-approval", "ACCEPTED")
	var unfinished: Node = await continue_slot()
	unfinished._interact()
	await frames()
	check(unfinished.dialogue.actions.get_child_count() == 2, "door offers an explicit early ending")
	unfinished.dialogue.actions.get_child(1).pressed.emit()
	await frames()
	check(unfinished.episode.visible and unfinished.episode.ending.text.contains("не приняли"),
		"early ending identifies the unapproved commission")
	unfinished = await continue_slot()
	check(unfinished.episode.visible and state.artist_order(ORDER).status == "ACCEPTED",
		"intentional early ending persists through Continue")
	create_slot("restart", "DRAWING", {"early": true,
		"order": {"group": 0, "point": 1, "seconds": 0, "started": true},
		"additional_orders": {"city": {"request_id": OTHER_REQUEST, "status": "COMPLETED"}}})
	var early: Node = await continue_slot()
	check(early != null and not early.episode.visible and early.player.controls_enabled, "old ending recovered automatically")
	check(state.artist_order(ORDER).point == 1 and state.artist_order("city").status == "COMPLETED",
		"art progress and portfolio are retained")
	create_slot("paid", "PAID", {"order": {"txid": TXID}, "journal": {REQUEST: receipt()}})
	var paid: Node = await continue_slot()
	check(state.artist_order(ORDER).status == "PAID", "correct pre-existing local receipt validates PAID offline")
	await check_door(paid, true, "validated PAID")
	check(paid != null and paid.episode.ending.text.contains("Тестовая выплата подтверждена")
		and paid.episode.work_summary.text.contains("подтверждено выплат 1"),
		"finale credits exactly one validated Testnet receipt")
	create_slot("payment-phone", "PAYMENT_PENDING", {"journal": {
		REQUEST: receipt({"status": "pending", "confirmations": 9})}})
	var payment_room: Node = await continue_slot()
	payment_room._show_phone()
	payment_room.phone.show_section("zcash", false)
	var wallet_labels: Array[Node] = payment_room.phone.find_children("*", "Label", true, false)
	check(wallet_labels.any(func(label):
		return label.text.contains(ADDRESS) and label.text.contains(TXID) \
			and label.text.contains("9 / 10") and label.text.contains("Игрок") and label.text.contains("Оператор")),
		"phone shows address, checked TXID, depth, and both next actions")
	create_slot("privacy-match", "PAID", {"order": {"txid": TXID}, "journal": {
		REQUEST: receipt({"confirmations": 10})}})
	var privacy_room: Node = await continue_slot()
	privacy_room._show_phone()
	privacy_room.phone.show_section("privacy", false)
	var apps = privacy_room.phone.apps
	await apps._load_privacy_receipt(ORDER)
	var missing: Label = privacy_room.phone.find_child("PublicComparison", true, false)
	check(missing != null and missing.text.contains("Публичного снимка для этого TXID нет"),
		"privacy never substitutes an unrelated public snapshot")
	var same_txid: String = apps.public_examples.shielded.txid
	var example := receipt({"txid": same_txid, "confirmations": 10})
	apps._render_txid_comparison(example)
	var matches: Array[Node] = privacy_room.phone.find_children("PublicComparison", "Label", true, false)
	var same_text: String = matches.back().text if matches.size() > 1 else ""
	check(same_text.contains(apps.public_examples.shielded.observed_at) and same_text.contains("нет в публичных выходах"),
		"privacy reads date and shielded fields from the exact matching snapshot")
	create_slot("interrupted", "PAYMENT_PENDING", {"journal": {REQUEST: receipt()}})
	await continue_slot()
	check(state.artist_order(ORDER).status == "PAID", "interrupted gameplay save recovers from the receipt journal")
	await _check_receipt_rejected("no-receipt", {"txid": TXID}, null)
	await _check_receipt_rejected("bad-journal", {"txid": TXID}, "not JSON")
	await _check_receipt_rejected("other-order", {"txid": TXID}, {OTHER_REQUEST: receipt()})
	await _check_receipt_rejected("wrong-amount", {"txid": TXID}, {REQUEST: receipt({"amount_zat": 100001})})
	await _check_receipt_rejected("wrong-address", {"txid": TXID, "payment_address": OTHER_ADDRESS}, {REQUEST: receipt()})
	await _check_receipt_rejected("wrong-depth", {"txid": TXID}, {REQUEST: receipt({"min_confirmations": 9})})
	await _check_receipt_rejected("wrong-txid", {"txid": OTHER_TXID}, {REQUEST: receipt()})
	await _check_receipt_rejected("duplicate-txid", {"txid": TXID},
		{REQUEST: receipt(), OTHER_REQUEST: receipt({"txid": TXID.to_upper()})})
	# Restore the original local journal in the review scenario and verify one recovery.
	state.storage_directory = profile_root.path_join("no-receipt")
	var file := FileAccess.open(state.storage_directory.path_join(LEDGER), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"version": 1, "requests": {REQUEST: receipt()}}))
		file.close()
	await continue_slot()
	check(state.artist_order(ORDER).status == "PAID" and not state.artist_order(ORDER).has("payment_review")
		and state.game_cash == 0, "review completes after the matching journal is restored without a reward")
	print("STAGE_06_1_FAILURES=", failures)
	quit(0 if failures == 0 else 1)
