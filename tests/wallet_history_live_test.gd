extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var txid := OS.get_environment("ZBW_TEST_RECEIPT_TXID")
	var address := OS.get_environment("ZBW_TEST_RECEIPT_ADDRESS")
	var amount := OS.get_environment("ZBW_TEST_RECEIPT_ZAT")
	if txid.is_empty() or address.is_empty() or not amount.is_valid_int() \
			or OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		quit(2)
		return
	var wallet := root.get_node("WalletAdapter")
	await wallet.refresh()
	print("WALLET_STATUS=", wallet.status, " HEIGHT=", wallet.height, " BALANCE=", wallet.balance_text())
	var balance_ok: bool = wallet.status == "ready" and wallet.balance_zat == int(amount)
	var history: Dictionary = await wallet.incoming_transactions()
	var matches: bool = false
	for entry in history.get("receipts", []):
		if entry.txid == txid and entry.address == address and entry.amount_zat == int(amount) and entry.shielded:
			matches = true
	var receipt: Dictionary = await wallet.incoming_transaction(txid, 10)
	var matched := 0
	for output in receipt.get("outputs", []):
		if output.shielded and output.address == address:
			matched += output.amount_zat
	print("HISTORY=", history.status, " MATCH=", matches, " RECEIPT=", receipt.status,
		" CONFIRMATIONS=", receipt.get("confirmations", -1), " MATCHED_ZAT=", matched)
	var unknown: Dictionary = await wallet.incoming_transaction("0".repeat(64))
	print("UNKNOWN=", unknown)
	var request: Dictionary = await wallet.create_receipt_request("live-probe", int(amount))
	var checked: Dictionary = await wallet.check_receipt_request("live-probe", txid)
	print("FRESH_ADDRESS=", request.has("address") and request.address != address,
		" UNRELATED_RECEIPT=", checked.get("reason", ""))
	var passed: bool = balance_ok and matches and receipt.status == "confirmed" \
		and receipt.confirmations >= 10 and matched == int(amount) \
		and unknown.get("reason") == "unknown_txid" and request.has("address") \
		and request.address != address and checked.get("reason") == "wrong_recipient"
	quit(0 if passed else 1)
