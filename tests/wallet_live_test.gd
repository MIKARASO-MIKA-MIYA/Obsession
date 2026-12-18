extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var wallet := root.get_node("WalletAdapter")
	var state := root.get_node("GameState")
	state.settings.reduced_motion = true
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await process_frame
	await process_frame
	await process_frame
	var room := current_scene
	room._show_phone()
	room.phone.show_section("finance")
	while wallet.busy:
		await wallet.state_changed
	print("WALLET_STATUS=", wallet.status)
	print("DETAIL=", wallet.detail)
	print("HEIGHT=", wallet.height)
	print("BALANCE=", wallet.balance_text())
	var correct: bool = wallet.status == "ready" and wallet.balance_zat >= 0 and room.phone.balance_label.text == wallet.balance_text()
	print("FINANCE_UI=", "PASS" if correct else "FAIL")
	quit(0 if correct else 1)