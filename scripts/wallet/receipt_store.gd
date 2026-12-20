extends RefCounted

const Receipts = preload("res://scripts/wallet/wallet_receipts.gd")
const FILE_NAME := "testnet_receipts.json"
var directory: String


func _init(storage_directory: String) -> void:
	directory = ProjectSettings.globalize_path(storage_directory)


# A short filesystem lock serializes writers sharing this profile.
func update(change: Callable) -> Dictionary:
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return {"status": "unavailable", "reason": "storage"}
	var lock_path := directory.path_join(FILE_NAME + ".lock")
	if DirAccess.make_dir_absolute(lock_path) != OK:
		return {"status": "unavailable", "reason": "storage_lock"}
	var records := read()
	var result: Dictionary = {"status": "unavailable", "reason": "storage"}
	if records.ok:
		result = change.call(records.requests)
		if result.get("write", false) and not _save(records.requests):
			result = {"status": "unavailable", "reason": "storage"}
	result.erase("write")
	DirAccess.remove_absolute(lock_path)
	return result


func read() -> Dictionary:
	var path := directory.path_join(FILE_NAME)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		if FileAccess.get_open_error() == ERR_FILE_NOT_FOUND:
			return {"ok": true, "requests": {}}
		return {"ok": false}
	var content: Variant = JSON.parse_string(file.get_as_text())
	if not content is Dictionary or content.get("version") != 1 or not content.get("requests") is Dictionary:
		return {"ok": false}
	for key in content.requests:
		var request: Variant = content.requests[key]
		if not request is Dictionary or not Receipts.test_address(request.get("address")) \
				or not Receipts.whole(request.get("amount_zat"), 1, Receipts.MAX_AMOUNT_ZAT) \
				or not Receipts.whole(request.get("min_confirmations"), 1, 1000) \
				or request.get("status") not in ["pending", "confirmed"]:
			return {"ok": false}
		var txid: Variant = request.get("txid")
		if not Receipts.hex_string(txid, 64) and not (txid == "" and request.status == "pending"):
			return {"ok": false}
		if request.has("confirmations"):
			var depth: Variant = request.confirmations
			if txid.is_empty() or not Receipts.whole(depth, 0, 0xffffffff) \
					or (request.status == "confirmed") != (depth >= request.min_confirmations):
				return {"ok": false}
			request.confirmations = int(depth)
		request.amount_zat = int(request.amount_zat)
		request.min_confirmations = int(request.min_confirmations)
	return {"ok": true, "requests": content.requests}


func _save(requests: Dictionary) -> bool:
	var path := directory.path_join(FILE_NAME)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 1, "requests": requests}))
	file.flush()
	var saved := file.get_error() == OK
	file.close()
	return saved and DirAccess.rename_absolute(temporary, path) == OK
