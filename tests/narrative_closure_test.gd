extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, title: String) -> void:
	print("PASS " if value else "FAIL ", title)
	if not value:
		failures += 1


func _run() -> void:
	var state := root.get_node("GameState")
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		quit(2)
		return
	state.settings.reduced_motion = true
	state.begin_new_game()
	state.complete_intro()
	var empty: Dictionary = state.chapter_summary()
	check(empty.approved == 0 and empty.paid == 0 and empty.earnings.contains("Подтверждённого заработка пока нет"),
		"no approved work or payment")
	state.work = {"decision": "statement"}
	check(state.chapter_summary() == empty, "legacy disclosure does not affect the ending")
	state.work.clear()
	state.flags.rent_resolve_choice = "unknown"
	check(state.chapter_summary() == empty, "unknown rent choice falls back to the old-save text")
	state.flags.erase("rent_resolve_choice")
	state.set_flag("rent_resolve_choice", false)
	check(state.chapter_summary().rent.contains("отложил"), "deferred rent choice is explicit")
	state.set_flag("rent_resolve_choice")
	check(state.chapter_summary().rent.contains("решил разобраться"), "resolve rent choice is reflected")
	state.artist_orders.mountains = {"status": "APPROVED"}
	var approved: Dictionary = state.chapter_summary()
	check(approved.approved == 1 and approved.paid == 0 and approved.earnings.contains("Заказчик принял работу"),
		"approved work without payment")
	state.artist_orders.mountains.status = "PAYMENT_PENDING"
	check(state.chapter_summary() == approved, "pending payment still counts as approved")

	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await process_frame
	await process_frame
	var room := current_scene
	var apps: RefCounted = room.phone.apps
	var shielded: Dictionary = apps.public_examples.shielded
	const OTHER_TXID := "3c89394561540093829bc9d134957a0ef68a8a6b196beee341edac93751a6a3c"
	check(apps._public_snapshot_for(shielded.txid) == shielded, "payout TXID matches the stored shielded snapshot")
	check(apps._public_snapshot_for(OTHER_TXID).is_empty(), "other payout TXID does not match the snapshot")

	state.artist_orders.mountains.merge({"status": "PAID", "txid": shielded.txid,
		"request_id": "art-mountains-" + "a".repeat(32)}, true)
	var paid: Dictionary = state.chapter_summary()
	check(paid.approved == 1 and paid.paid == 1 and paid.earnings.contains("shielded")
		and not paid.reflection.is_empty(), "confirmed payout in chapter summary")
	var receipt_store := FileAccess.open(state.storage_directory.path_join("testnet_receipts.json"), FileAccess.WRITE)
	const ADDRESS := "utest1localfixtureaddress"
	receipt_store.store_string(JSON.stringify({"version": 1, "requests": {
		state.artist_orders.mountains.request_id: {"status": "confirmed", "txid": shielded.txid,
			"address": ADDRESS, "amount_zat": 100000, "min_confirmations": 10}
	}}))
	receipt_store.close()
	room.phone.show_section("privacy", false)
	await apps._load_privacy_receipt("mountains")
	var labels := _phone_text(room.phone.body)
	var txid: String = shielded.txid
	var hash_lines := "%s\n%s" % [txid.left(32), txid.substr(32)]
	check(labels.count(hash_lines) == 2 and labels.contains(ADDRESS) and labels.contains("100000 zatoshi")
		and labels.contains("data/privacy_testnet.json"), "matched snapshot and local receipt show the same TXID")
	apps._set_audience(2)
	labels = _phone_text(room.phone.body)
	check(labels.count(hash_lines) == 2 and not labels.contains(ADDRESS) and not labels.contains("100000 zatoshi")
		and labels.contains("10 подтверждений"), "observer keeps TXID and depth while hiding wallet details")
	state.artist_orders.mountains.txid = OTHER_TXID
	await apps._load_privacy_receipt("mountains")
	labels = _phone_text(room.phone.body)
	check(labels.contains("Публичный снимок для этого TXID отсутствует") and not labels.contains(hash_lines),
		"no unrelated public evidence appears for another TXID")

	for id in ["order_accepted", "drawing_failed", "payment_received"]:
		var conversation: Dictionary = room.dialogue.conversations.get(id, {})
		var nodes: Dictionary = conversation.get("nodes", {})
		var start: String = conversation.get("start", "")
		check(nodes.has(start) and nodes.size() in [2, 3], "authored conversation shape: " + id)
		room._queue_artist_dialogue(id)
		await process_frame
		for _i in nodes.size():
			var line: Dictionary = room.dialogue.current
			check(room.dialogue.active and line.get("kind") == "thought" and line.get("speaker") == "Герой"
				and not str(line.get("text", "")).is_empty(), "valid dialogue line: " + id)
			room.dialogue.advance()
		check(not room.dialogue.active and room.overlay.is_empty() and room.player.controls_enabled,
			"dialogue reads to the end and restores movement: " + id)

	state.set_flag("rent_notice_read")
	state.set_flag("refrigerator_checked")
	room._set_overlay("dialogue")
	room.dialogue.start_dialogue("door_ready")
	check(room.dialogue.line_label.text.contains(paid.earnings) and room.dialogue.line_label.text.contains(paid.rent),
		"door dialogue uses the same earnings and rent summary")
	room.dialogue.actions.get_child(0).pressed.emit()
	check(room.episode.visible and room.episode.work_summary.text.contains(paid.earnings)
		and room.episode.work_summary.text.contains(paid.rent), "episode renders the same outcome")
	quit(0 if failures == 0 else 1)


func _phone_text(body: Control) -> String:
	var lines: PackedStringArray = []
	for label in body.find_children("*", "Label", true, false):
		lines.append(label.text)
	return "\n".join(lines)
