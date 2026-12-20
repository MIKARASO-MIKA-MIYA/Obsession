extends Node

signal state_changed
signal receipt_confirmed(request_id: String, txid: String, amount_zat: int)

const Receipts = preload("res://scripts/wallet/wallet_receipts.gd")
const ReceiptStore = preload("res://scripts/wallet/receipt_store.gd")
const SCALE := Receipts.SCALE
const METHODS := ["getblockchaininfo", "getbalance", "getnewaddress", "listtransactions", "gettransaction"]
const BALANCE_TTL := 60.0
const MAX_TIP_AGE := 3600

var status := "unconfigured"
var _detail := "Укажите путь к локальному RPC cookie."
var detail: String:
	get:
		return StoryContent.text(_detail)
var height := -1
var balance_zat := -1
var busy := false
var last_verified := ""
var _http: HTTPRequest
var _endpoint := ""
var _authorization := ""
var _balance_timer: Timer
var _request_id := 0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 6.0
	_http.max_redirects = 0
	_http.body_size_limit = 1048576
	add_child(_http)
	_balance_timer = Timer.new()
	_balance_timer.one_shot = true
	_balance_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_balance_timer.ignore_time_scale = true
	_balance_timer.wait_time = BALANCE_TTL
	_balance_timer.timeout.connect(_expire_balance)
	add_child(_balance_timer)


func refresh() -> void:
	if busy:
		return
	_invalidate_balance()
	if not await _connect_synced():
		return
	var response := await _rpc("getbalance")
	if not response.ok:
		_finish("error", "Не удалось прочитать баланс.")
		return
	var amount := Receipts.amount_zat(response.value)
	if amount < 0:
		_finish("error", "Некорректный ответ о балансе.")
		return
	balance_zat = amount
	last_verified = Time.get_datetime_string_from_system()
	_balance_timer.start()
	_finish("ready", "Подключено к Zcash Testnet. Баланс получен из zecd.")


func _connect_synced() -> bool:
	busy = true
	height = -1
	var cookie_path := OS.get_environment("ZCASH_RPC_COOKIE_FILE")
	var port := OS.get_environment("ZCASH_RPC_PORT")
	if port.is_empty():
		port = "18232"
	if cookie_path.is_empty():
		return _connection_failed("unconfigured", "Локальный кошелёк не настроен.")
	if not port.is_valid_int() or int(port) < 1 or int(port) > 65535:
		return _connection_failed("error", "Некорректный локальный RPC порт.")
	var file := FileAccess.open(cookie_path, FileAccess.READ)
	if file == null or file.get_length() > 4096:
		return _connection_failed("offline", "RPC cookie недоступен.")
	var cookie := file.get_as_text().strip_edges()
	file.close()
	if not ":" in cookie or "\n" in cookie or "\r" in cookie:
		return _connection_failed("offline", "Некорректный RPC cookie.")
	_endpoint = "http://127.0.0.1:" + str(int(port))
	_authorization = "Authorization: Basic " + Marshalls.utf8_to_base64(cookie)
	cookie = ""
	status = "connecting"
	_detail = "Проверяем локальный zecd…"
	state_changed.emit()
	var response := await _rpc("getblockchaininfo")
	if not response.ok:
		return _connection_failed("offline" if response.get("transport", false) else "error",
			"Не удалось проверить состояние локального zecd.")
	var chain: Variant = response.value
	if not chain is Dictionary or not chain.get("chain") is String:
		return _connection_failed("error", "Некорректный ответ сети.")
	if chain.chain != "test":
		return _connection_failed("wrong_network", "Разрешена только Zcash Testnet.")
	if not Receipts.whole(chain.get("blocks"), 0, 0xffffffff) \
			or not Receipts.whole(chain.get("headers"), 0, 0xffffffff) \
			or not chain.get("initialblockdownload") is bool or chain.headers < chain.blocks:
		return _connection_failed("error", "Не удалось определить состояние синхронизации.")
	height = int(chain.blocks)
	if chain.initialblockdownload or chain.headers > chain.blocks:
		return _connection_failed("syncing", "Кошелёк синхронизируется. Баланс пока недоступен.")
	var now := int(Time.get_unix_time_from_system())
	if height == 0 or not Receipts.hex_string(chain.get("bestblockhash"), 64) \
			or not Receipts.whole(chain.get("time"), 1, now + 7200) or now - int(chain.time) > MAX_TIP_AGE:
		return _connection_failed("error", "Не удалось подтвердить актуальность вершины Testnet.")
	return true


func _connection_failed(next_status: String, message: String) -> bool:
	_finish(next_status, message)
	return false


func _rpc(method: String) -> Dictionary:
	return await _rpc_params(method, [])


func _rpc_params(method: String, params: Array) -> Dictionary:
	if method not in METHODS:
		return {"ok": false}
	_request_id += 1
	var id := str(_request_id)
	var payload := JSON.stringify({"jsonrpc": "1.0", "id": id, "method": method, "params": params})
	var error := _http.request(_endpoint, PackedStringArray(["Content-Type: application/json", _authorization]), HTTPClient.METHOD_POST, payload)
	if error != OK:
		return {"ok": false, "transport": true}
	var response: Array = await _http.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "transport": true}
	var parsed: Variant = JSON.parse_string(response[3].get_string_from_utf8())
	if not parsed is Dictionary or parsed.get("id") != id or not parsed.has("error") \
			or not parsed.has("result"):
		return {"ok": false}
	if parsed.error != null:
		var rpc_error: Variant = parsed.error
		if rpc_error is Dictionary and Receipts.whole(rpc_error.get("code"), -65536, 65536):
			return {"ok": false, "code": int(rpc_error.code)}
		return {"ok": false}
	if response[1] != 200:
		return {"ok": false, "transport": true}
	return {"ok": true, "value": parsed.result}


func _finish(next_status: String, message: String) -> void:
	if next_status not in ["ready", "connected"]:
		_invalidate_balance()
	status = next_status
	_detail = message
	busy = false
	_authorization = ""
	state_changed.emit()


func balance_text() -> String:
	if status != "ready" or balance_zat < 0:
		return StoryContent.text("Недоступен")
	return "%d.%08d TAZ" % [floori(float(balance_zat) / SCALE), balance_zat % SCALE]


func _expire_balance() -> void:
	_invalidate_balance()
	if not busy:
		_finish("connected", "Баланс устарел. Обновите данные.")


func _invalidate_balance() -> void:
	balance_zat = -1
	last_verified = ""
	_balance_timer.stop()


func _finish_query(result: Dictionary) -> Dictionary:
	if result.status == "unavailable":
		_finish("error", "Не удалось проверить данные Testnet.")
	elif balance_zat >= 0:
		_finish("ready", "Подключено к Zcash Testnet. Баланс получен из zecd.")
	else:
		_finish("connected", "Подключено к Zcash Testnet. Обновите баланс.")
	return result


func new_test_address() -> Dictionary:
	if busy or not await _connect_synced():
		return {"status": "unavailable", "reason": "connection"}
	return _finish_query(await _issue_address())


func _issue_address() -> Dictionary:
	# A single Orchard receiver keeps the issued UA equal to zecd's history address.
	var reply := await _rpc_params("getnewaddress", ["", "orchard"])
	if not reply.ok or not Receipts.test_address(reply.value):
		return {"status": "unavailable", "reason": "address_rpc"}
	return {"status": "pending", "address": reply.value}


func incoming_transactions(count: int = 20, skip: int = 0) -> Dictionary:
	if count < 1 or count > 100 or skip < 0:
		return {"status": "failed", "reason": "invalid_page"}
	if busy or not await _connect_synced():
		return {"status": "unavailable", "reason": "connection"}
	var reply := await _rpc_params("listtransactions", ["*", count, skip])
	if reply.get("transport", false):
		return _finish_query({"status": "unavailable", "reason": "rpc_interrupted"})
	if not reply.ok or not reply.value is Array or reply.value.size() > count:
		return _finish_query({"status": "unavailable", "reason": "history_rpc"})
	var entries: Array[Dictionary] = []
	for entry in reply.value:
		if entry is Dictionary and entry.get("category") == "send":
			continue
		if not entry is Dictionary or entry.get("category") != "receive" \
				or not Receipts.hex_string(entry.get("txid"), 64) \
				or not Receipts.whole(entry.get("confirmations"), -1, 0xffffffff):
			return _finish_query({"status": "unavailable", "reason": "invalid_history"})
		var receipt := Receipts.output(entry)
		if receipt.is_empty():
			return _finish_query({"status": "unavailable", "reason": "invalid_history"})
		receipt.merge({"txid": entry.txid, "confirmations": int(entry.confirmations), "wallet_owned": true,
			"status": _receipt_status(int(entry.confirmations), 1)})
		entries.append(receipt)
	return _finish_query({"status": "available", "receipts": entries})


func incoming_transaction(txid: String, min_confirmations: int = 1) -> Dictionary:
	if not Receipts.hex_string(txid, 64) or not Receipts.whole(min_confirmations, 1, 1000):
		return {"status": "failed", "reason": "invalid_query"}
	if busy or not await _connect_synced():
		return {"status": "unavailable", "reason": "connection"}
	return _finish_query(await _read_receipt(txid.to_lower(), min_confirmations))


func _read_receipt(txid: String, min_confirmations: int) -> Dictionary:
	var reply := await _rpc_params("gettransaction", [txid])
	if reply.get("transport", false):
		return {"status": "unavailable", "reason": "rpc_interrupted"}
	if not reply.ok:
		if reply.get("code") == -5:
			return {"status": "pending", "reason": "unknown_txid"}
		return {"status": "unavailable", "reason": "transaction_rpc"}
	var tx: Variant = reply.value
	if not tx is Dictionary or tx.get("txid") != txid or not tx.get("details") is Array \
			or not Receipts.whole(tx.get("confirmations"), -1, 0xffffffff):
		return {"status": "unavailable", "reason": "invalid_transaction"}
	var confirmations := int(tx.confirmations)
	if confirmations > 0 and not Receipts.hex_string(tx.get("blockhash"), 64):
		return {"status": "unavailable", "reason": "invalid_transaction"}
	var outputs: Array[Dictionary] = []
	var indices := {}
	for entry in tx.details:
		if entry is Dictionary and entry.get("category") == "send":
			continue
		if not entry is Dictionary or entry.get("category") != "receive":
			return {"status": "unavailable", "reason": "invalid_transaction"}
		var output := Receipts.output(entry)
		var key := "%s:%s" % [output.get("pool"), output.get("vout")]
		if output.is_empty() or indices.has(key):
			return {"status": "unavailable", "reason": "invalid_transaction"}
		indices[key] = true
		outputs.append(output)
	if outputs.is_empty():
		return {"status": "failed", "reason": "no_wallet_receipt"}
	return {"status": _receipt_status(confirmations, min_confirmations), "txid": txid,
		"confirmations": confirmations, "blockhash": tx.get("blockhash", ""),
		"wallet_owned": true, "outputs": outputs}


func _receipt_status(confirmations: int, minimum: int) -> String:
	if confirmations < 0:
		return "failed"
	return "confirmed" if confirmations >= minimum else "pending"


func _store() -> RefCounted:
	var state := get_node("/root/GameState")
	return ReceiptStore.new(state.storage_directory)


func receipt_request(request_id: String) -> Dictionary:
	var ledger: Dictionary = _store().read()
	if not ledger.ok:
		return {"status": "unavailable", "reason": "storage"}
	return ledger.requests.get(request_id, {"status": "failed", "reason": "unknown_request"})


func unique_confirmed_receipt(request_id: String) -> Dictionary:
	var ledger: Dictionary = _store().read()
	if not ledger.ok:
		return {}
	var receipt: Dictionary = ledger.requests.get(request_id, {})
	if receipt.get("status") != "confirmed":
		return {}
	for other_id in ledger.requests:
		var other: Dictionary = ledger.requests[other_id]
		if other_id != request_id and other.status == "confirmed" and other.txid.to_lower() == receipt.txid.to_lower():
			return {}
	return receipt


func create_receipt_request(request_id: String, amount_zat: int, min_confirmations: int = 10) -> Dictionary:
	if request_id.is_empty() or request_id.length() > 128 \
			or not Receipts.whole(amount_zat, 1, Receipts.MAX_AMOUNT_ZAT) \
			or not Receipts.whole(min_confirmations, 1, 1000):
		return {"status": "failed", "reason": "invalid_request"}
	if busy:
		return {"status": "unavailable", "reason": "busy"}
	var existing := receipt_request(request_id)
	if existing.status == "unavailable":
		return existing
	if existing.has("address"):
		return _same_request(existing, amount_zat, min_confirmations)
	if not await _connect_synced():
		return {"status": "unavailable", "reason": "connection"}
	var issued := await _issue_address()
	if issued.status == "unavailable":
		return _finish_query(issued)
	var result: Dictionary = _store().update(func(requests: Dictionary) -> Dictionary:
		if requests.has(request_id):
			return _same_request(requests[request_id], amount_zat, min_confirmations)
		for request in requests.values():
			if request.address == issued.address:
				return {"status": "unavailable", "reason": "duplicate_address"}
		var record := {"status": "pending", "address": issued.address, "amount_zat": amount_zat,
			"min_confirmations": min_confirmations, "txid": ""}
		requests[request_id] = record
		return record.merged({"write": true})
	)
	return _finish_query(result)


func _same_request(existing: Dictionary, amount_zat: int, min_confirmations: int) -> Dictionary:
	if existing.amount_zat != amount_zat or existing.min_confirmations != min_confirmations:
		return {"status": "failed", "reason": "request_conflict"}
	return existing.duplicate()


func check_receipt_request(request_id: String, txid: String = "") -> Dictionary:
	var request := receipt_request(request_id)
	if not request.has("address"):
		return request
	if request.status == "confirmed":
		return request.merged({"newly_confirmed": false})
	if txid.is_empty():
		txid = request.txid
	if not Receipts.hex_string(txid, 64):
		if txid.is_empty():
			return {"status": "pending", "reason": "awaiting_txid"}
		return {"status": "failed", "reason": "invalid_query"}
	if busy or not await _connect_synced():
		return {"status": "unavailable", "reason": "connection"}
	txid = txid.to_lower()
	var receipt := await _read_receipt(txid, request.min_confirmations)
	if not receipt.has("outputs") or receipt.status == "failed":
		return _finish_query(receipt)
	var match_result := _match_receipt(request, receipt.outputs)
	if not match_result.is_empty():
		return _finish_query({"status": "failed", "reason": match_result})
	var result: Dictionary = _store().update(_record_receipt.bind(request_id, request, receipt))
	_finish_query(result)
	if result.get("newly_confirmed", false):
		receipt_confirmed.emit(request_id, txid, result.amount_zat)
	return result


func _match_receipt(request: Dictionary, outputs: Array) -> String:
	var amount := 0
	for output in outputs:
		if output.address == request.address and output.shielded:
			if output.amount_zat > request.amount_zat - amount:
				return "wrong_amount"
			amount += output.amount_zat
	if amount == 0:
		return "wrong_recipient"
	return "" if amount == request.amount_zat else "wrong_amount"


func _record_receipt(requests: Dictionary, request_id: String, request: Dictionary, receipt: Dictionary) -> Dictionary:
	var current: Dictionary = requests.get(request_id, {})
	if current.get("status") == "confirmed":
		return current.merged({"newly_confirmed": false})
	if current != request:
		return {"status": "unavailable", "reason": "request_changed"}
	for other_id in requests:
		if other_id != request_id and requests[other_id].status == "confirmed" \
				and requests[other_id].txid.to_lower() == receipt.txid.to_lower():
			return {"status": "failed", "reason": "txid_already_used"}
	var confirmed: bool = receipt.status == "confirmed"
	current.txid = receipt.txid
	current.status = receipt.status
	current.confirmations = receipt.confirmations
	requests[request_id] = current
	return current.merged({"write": true, "newly_confirmed": confirmed})
