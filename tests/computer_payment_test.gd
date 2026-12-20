extends "res://tests/artist_flow_test.gd"

const FIXTURE_TXID := "7777777777777777777777777777777777777777777777777777777777777777"


func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty() or OS.get_environment("ZBW_PC_RPC_FIXTURE") != "1":
		quit(2)
		return
	var threshold := OS.get_environment("ZBW_PC_FIXTURE_THRESHOLD").to_int()
	state.settings.reduced_motion = true
	state.begin_new_game()
	state.complete_intro()
	state.apartment_room = "workroom"
	state.player_x = 740.0
	check(state.artist_transition("mountains", "ACCEPTED") and state.artist_transition("mountains", "DRAWING"), "fixture uses the normal order transitions")
	for group in Catalog.PATHS.mountains.size():
		for point in range(1, Catalog.PATHS.mountains[group].size()):
			check(state.artist_checkpoint("mountains", group, point, 0.0, true), "fixture sequential anchor")
		check(state.artist_checkpoint("mountains", group + 1, 0, 0.0, true), "fixture completes a group")
	check(state.artist_transition("mountains", "SUBMITTED") and state.artist_transition("mountains", "APPROVED"), "fixture hands off and approves the artwork")
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await frames(12)
	room = current_scene
	await action("interact")
	await open_browser_site()
	await press("Orders")
	await press("Order_mountains")
	await press("IssueArtistPayment")
	await _wait_wallet()
	var order: Dictionary = state.artist_order("mountains")
	var request: Dictionary = wallet.receipt_request(order.request_id)
	check(order.status == "PAYMENT_PENDING" and request.get("amount_zat") == 100000 and request.get("min_confirmations") == threshold,
		"PC creates the exact local Testnet fixture request")
	check(room.desktop.pc.find_child("PcCopyAddress", true, false) != null and room.desktop.pc.find_child("PcCopyRequest", true, false) != null,
		"PC shows the payment address and export actions")
	await press("PcCheckPayment")
	await _wait_wallet()
	check(state.artist_order("mountains").status == "PAYMENT_PENDING" and room.desktop.pc.browser.site.confirmations.get("mountains") == threshold - 1,
		"one confirmation short is displayed without marking paid")
	await press("PcCheckPayment")
	await _wait_wallet()
	order = state.artist_order("mountains")
	check(order.status == "PAID" and order.txid == FIXTURE_TXID, "the configured threshold marks the matching fixture paid")
	check(room.desktop.pc.find_child("PcCopyTxid", true, false) != null and room.desktop.pc.find_child("IssueArtistPayment", true, false) == null,
		"paid page displays TXID action and cannot create another request")
	await press("ArtistPayments")
	check(room.desktop.pc.find_child("Payout_mountains", true, false) != null, "paid order appears in PC payment history")
	await action("pause_game")
	check(state.load_game() and state.artist_order("mountains").status == "PAID", "receipt restores PAID from saved profile")
	var repeated: Dictionary = await state.check_artist_payment("mountains", FIXTURE_TXID)
	check(repeated.status == "confirmed" and not repeated.get("newly_confirmed", true), "repeat confirmation cannot credit twice")
	await action("phone")
	await press("Tab_zcash")
	await _wait_wallet()
	check(room.phone.find_child("SelectArtist_mountains", true, false) != null and state.artist_order("mountains").status == "PAID",
		"same paid state remains visible in phone")
	await action("pause_game")
	room._return_to_menu()
	await frames(12)
	print("COMPUTER_PAYMENT_FIXTURE failures=", failures)
	quit(0 if failures == 0 else 1)


func _wait_wallet() -> void:
	while wallet.busy or room.desktop.busy:
		await process_frame
	await frames()
