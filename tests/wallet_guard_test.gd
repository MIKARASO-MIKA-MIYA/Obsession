extends SceneTree

class StubWallet:
	extends "res://scripts/wallet/wallet_adapter.gd"

	var calls: Array[String] = []
	var synthetic_chain: Dictionary
	var synthetic_balance: Variant = -1

	func _rpc(method: String) -> Dictionary:
		calls.append(method)
		var result: Variant = synthetic_chain if method == "getblockchaininfo" else synthetic_balance
		return {"ok": true, "value": result}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if directory.is_empty():
		printerr("Set ZBW_TEST_DATA_DIR to a fresh directory.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	var cookie_path := directory.path_join("synthetic-cookie")
	var cookie := FileAccess.open(cookie_path, FileAccess.WRITE)
	if cookie == null:
		quit(2)
		return
	cookie.store_string("test-only:synthetic")
	cookie.close()
	OS.set_environment("ZCASH_RPC_COOKIE_FILE", cookie_path)
	OS.set_environment("ZCASH_RPC_PORT", "18232")
	var adapter := StubWallet.new()
	root.add_child(adapter)
	adapter.synthetic_chain = {"chain": "main", "blocks": 100, "headers": 100}
	adapter.refresh()
	var wrong_network: bool = adapter.status == "wrong_network" and adapter.calls == ["getblockchaininfo"] and adapter.balance_zat == -1
	print("WRONG_NETWORK_BLOCKS_BALANCE=", "PASS" if wrong_network else "FAIL")
	adapter.calls.clear()
	adapter.synthetic_chain = {"chain": "test", "blocks": 90, "headers": 100, "initialblockdownload": true}
	adapter.refresh()
	var syncing: bool = adapter.status == "syncing" and adapter.calls == ["getblockchaininfo"] and adapter.balance_zat == -1
	print("SYNCING_BLOCKS_BALANCE=", "PASS" if syncing else "FAIL")
	adapter.calls.clear()
	adapter.synthetic_chain = {"chain": "test", "blocks": 100, "headers": 100}
	adapter.refresh()
	var unknown_sync: bool = adapter.status == "error" and adapter.calls == ["getblockchaininfo"]
	print("UNKNOWN_SYNC_BLOCKS_BALANCE=", "PASS" if unknown_sync else "FAIL")
	adapter.synthetic_chain.merge({"initialblockdownload": false, "bestblockhash": "a".repeat(64),
		"time": int(Time.get_unix_time_from_system())})
	adapter.synthetic_balance = "invalid"
	adapter.refresh()
	var invalid: bool = adapter.status == "error" and adapter.balance_zat == -1 and adapter.balance_text() == "Недоступен"
	print("INVALID_BALANCE_BLOCKED=", "PASS" if invalid else "FAIL")
	adapter.queue_free()
	await process_frame
	quit(0 if wrong_network and syncing and unknown_sync and invalid else 1)
