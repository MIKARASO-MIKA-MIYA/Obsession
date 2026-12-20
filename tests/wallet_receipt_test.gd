extends SceneTree

const TXID := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const UNKNOWN := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const ADDRESS := "utest1aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const OTHER := "utest1bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

class StubWallet extends "res://scripts/wallet/wallet_adapter.gd":
	var chain := {"chain": "test", "blocks": 200, "headers": 200, "initialblockdownload": false,
		"bestblockhash": "1".repeat(64), "time": int(Time.get_unix_time_from_system())}
	var tx: Dictionary
	var address: String
	var calls: Array[String] = []
	var transport_failure := false
	var transaction_interrupted := false

	func _rpc(method: String) -> Dictionary:
		calls.append(method)
		if transport_failure:
			return {"ok": false, "transport": true}
		return {"ok": true, "value": chain if method == "getblockchaininfo" else 0.125}

	func _rpc_params(method: String, params: Array) -> Dictionary:
		calls.append(method)
		match method:
			"getnewaddress":
				return {"ok": true, "value": address}
			"gettransaction":
				if transaction_interrupted:
					return {"ok": false, "transport": true}
				if params[0] != tx.txid:
					return {"ok": false, "code": -5}
				return {"ok": true, "value": tx.duplicate(true)}
		return {"ok": false}


var failures := 0
var signals := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, title: String) -> void:
	print("PASS " if condition else "FAIL ", title)
	if not condition:
		failures += 1


func _run() -> void:
	var expected_status := OS.get_environment("ZBW_TEST_RPC_STATUS")
	if not expected_status.is_empty():
		var adapter := root.get_node("WalletAdapter")
		await adapter.refresh()
		check(adapter.status == expected_status and adapter.balance_zat == -1
			and adapter._authorization.is_empty(), "HTTP failure " + expected_status)
		quit(0 if failures == 0 else 1)
		return
	var directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if directory.is_empty():
		quit(2)
		return
	var cookie := FileAccess.open(directory.path_join("fixture.cookie"), FileAccess.WRITE)
	if cookie == null:
		quit(2)
		return
	cookie.store_string("stub:private-fixture-marker")
	cookie.close()
	OS.set_environment("ZCASH_RPC_COOKIE_FILE", directory.path_join("fixture.cookie"))
	var wallet := StubWallet.new()
	wallet.address = ADDRESS
	wallet.tx = {"txid": TXID, "confirmations": 0, "details": [
		{"vout": 0, "pool": "ironwood", "category": "receive", "address": ADDRESS,
			"amount": 0.125, "memo": "6869", "memoStr": "hi"}]}
	root.add_child(wallet)
	wallet.receipt_confirmed.connect(func(_id: String, _txid: String, _amount: int): signals += 1)

	if "--reload" in OS.get_cmdline_user_args():
		var restored := await wallet.check_receipt_request("one")
		check(restored.status == "confirmed" and not restored.newly_confirmed
			and signals == 0 and wallet.calls.is_empty(), "fresh Godot process cannot replay")
		quit(0 if failures == 0 else 1)
		return

	await wallet.refresh()
	check(wallet.status == "ready" and wallet.balance_zat == 12_500_000, "ready balance in zatoshi")
	wallet.chain.time -= 3601
	await wallet.refresh()
	check(wallet.status == "error" and wallet.balance_zat == -1, "stale tip invalidates balance")
	wallet.chain.time += 3601
	var request := await wallet.create_receipt_request("one", 12_500_000)
	check(request.get("address") == ADDRESS and request.status == "pending", "persist fresh address")
	var unknown := await wallet.check_receipt_request("one", UNKNOWN)
	check(unknown.status == "pending" and unknown.reason == "unknown_txid", "unknown TXID waits")
	wallet.tx.details[0].amount = 0.124
	var wrong_amount := await wallet.check_receipt_request("one", TXID)
	check(wrong_amount.get("reason") == "wrong_amount", "wrong amount cannot credit")
	wallet.tx.details[0].amount = 0.125
	wallet.tx.details[0].address = OTHER
	var wrong_recipient := await wallet.check_receipt_request("one", TXID)
	check(wrong_recipient.get("reason") == "wrong_recipient", "wrong recipient cannot credit")
	wallet.tx.details[0].address = ADDRESS
	wallet.tx.details.append(wallet.tx.details[0].duplicate())
	var malformed := await wallet.check_receipt_request("one", TXID)
	check(malformed.status == "unavailable", "duplicate output fails closed")
	wallet.tx.details.pop_back()
	var unconfirmed := await wallet.check_receipt_request("one", TXID)
	check(unconfirmed.status == "pending" and unconfirmed.confirmations == 0 and signals == 0
		and wallet.receipt_request("one").txid == TXID, "unconfirmed receipt persisted without reward")
	var apps = load("res://scripts/phone/phone_work_apps.gd").new(null)
	check(apps._artist_check_note("mountains", wrong_amount).contains("Сумма не совпадает"), "phone explains wrong amount")
	check(apps._artist_check_note("mountains", wrong_recipient).contains("другому получателю"), "phone explains wrong recipient")
	check(apps._artist_check_note("mountains", unconfirmed).contains("0 / 10"), "phone shows zero confirmations")
	var conflicting := await wallet.create_receipt_request("one", 12_500_001)
	check(conflicting.get("reason") == "request_conflict"
		and apps._artist_check_note("mountains", conflicting).contains("Повторная заявка"), "phone explains conflicting repeat request")
	wallet.transaction_interrupted = true
	var interrupted := await wallet.check_receipt_request("one")
	check(interrupted.get("reason") == "rpc_interrupted" and signals == 0
		and apps._artist_check_note("mountains", interrupted).contains("оборвалась"), "phone explains interrupted check")
	wallet.transaction_interrupted = false
	wallet.transport_failure = true
	var offline := await wallet.check_receipt_request("one")
	check(offline.get("reason") == "connection"
		and apps._artist_check_note("mountains", offline).contains("RPC недоступен"), "phone explains unreachable RPC")
	wallet.transport_failure = false
	var memo := await wallet.incoming_transaction(TXID)
	check(memo.outputs[0].memo_text == "hi" and memo.outputs[0].memo_hex == "6869", "memo bytes and text")
	wallet.tx.confirmations = 9
	var no_block := await wallet.check_receipt_request("one")
	check(no_block.status == "unavailable", "positive confirmation needs a block hash")
	wallet.tx.blockhash = "e".repeat(64)
	var shallow := await wallet.check_receipt_request("one")
	check(shallow.status == "pending" and signals == 0
		and wallet.receipt_request("one").confirmations == 9, "nine confirmations remain pending after reload")
	wallet.tx.confirmations = 10
	var confirmed := await wallet.check_receipt_request("one")
	check(confirmed.status == "confirmed" and confirmed.newly_confirmed and signals == 1, "credit at ten confirmations")
	var repeated := await wallet.check_receipt_request("one", TXID)
	check(not repeated.newly_confirmed and signals == 1, "same request cannot replay")
	wallet.address = OTHER
	await wallet.create_receipt_request("two", 12_500_000)
	wallet.tx.details[0].address = OTHER
	var reused := await wallet.check_receipt_request("two", TXID)
	check(reused.get("reason") == "txid_already_used" and signals == 1
		and apps._artist_check_note("mountains", reused).contains("уже зачтён"), "TXID cannot credit a second request")
	wallet.transport_failure = true
	await wallet.refresh()
	check(wallet.status == "offline" and wallet.balance_zat == -1, "disconnection hides cached balance")
	var saved := FileAccess.get_file_as_string(directory.path_join("testnet_receipts.json"))
	check(not "private-fixture-marker" in saved and not "6869" in saved, "cookie and memo absent from journal")
	quit(0 if failures == 0 else 1)
