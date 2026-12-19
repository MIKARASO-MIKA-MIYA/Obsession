extends Node

signal state_changed
signal settings_changed
signal artist_dialogue_requested

const ART_EVENTS := {"ACCEPTED": "order_accepted", "DRAWING": "drawing_started",
	"FAILED": "drawing_failed", "COMPLETED": "drawing_completed",
	"SUBMITTED": "order_submitted", "APPROVED": "order_approved",
	"PAYMENT_PENDING": "payment_pending", "PAID": "payment_received"}

const SAVE_FORMAT := 2
const APARTMENT := "apartment"
const INITIAL_ROOM := "bedroom"
const INITIAL_X := 220.0
const SAVE_NAME := "progress.json"
const SETTINGS_NAME := "settings.cfg"
const ArtistCatalog = preload("res://scripts/artist/catalog.gd")
const ARTIST_CONFIRMATIONS := 10
const WORK_AMOUNT_ZAT := 2_000_000
const WORK_CONFIRMATIONS := 10

var location := "intro"
var apartment_room := INITIAL_ROOM
var flags: Dictionary = {}
var player_x := INITIAL_X
var controls_hint_pending := false
var game_cash := 0
var work: Dictionary = {}
var artist_orders: Dictionary = {}
var _artist_dialogues: Array[String] = []
var settings := {"fullscreen": false, "reduced_motion": false}
var storage_directory := "user://"


func _ready() -> void:
	var test_directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if not test_directory.is_empty():
		storage_directory = test_directory
	WalletAdapter.receipt_confirmed.connect(_on_work_receipt)
	load_settings()
	if not DisplayServer.get_name() == "headless":
		apply_display_settings()


func begin_new_game() -> void:
	location = "intro"
	controls_hint_pending = false
	apartment_room = INITIAL_ROOM
	flags.clear()
	player_x = INITIAL_X
	game_cash = 0
	work.clear()
	artist_orders.clear()
	_artist_dialogues.clear()
	save_game()
	state_changed.emit()


func complete_intro() -> void:
	location = APARTMENT
	controls_hint_pending = true
	set_flag("intro_completed")
	save_game()


func has_flag(key: String) -> bool:
	return bool(flags.get(key, false))


func set_flag(key: String, value: bool = true) -> void:
	if has_flag(key) == value and flags.has(key):
		return
	flags[key] = value
	flags["apartment_exit_unlocked"] = has_flag("rent_notice_read") and has_flag("refrigerator_checked")
	state_changed.emit()


func conditions_met(conditions: Dictionary) -> bool:
	for key in conditions:
		if has_flag(str(key)) != bool(conditions[key]):
			return false
	return true


func apply_events(events: Array) -> void:
	for event in events:
		if not event is Dictionary:
			continue
		match event.get("type", ""):
			"set_flag":
				set_flag(str(event.get("key", "")), bool(event.get("value", true)))
			"review_work_at_desk":
				review_work_at_desk()
			"unlock_location":
				set_flag("location_%s_unlocked" % str(event.get("location", "")))


func location_available(id: String, initial: bool = false) -> bool:
	return initial or id == location or has_flag("location_%s_unlocked" % id)


func progress() -> int:
	var completed := int(has_flag("rent_notice_read")) + int(has_flag("refrigerator_checked"))
	return completed


func _storage_path(file_name: String) -> String:
	return storage_directory.path_join(file_name)


func _ensure_storage() -> bool:
	var absolute_path := ProjectSettings.globalize_path(storage_directory)
	return DirAccess.make_dir_recursive_absolute(absolute_path) == OK or DirAccess.dir_exists_absolute(absolute_path)


func _read_save() -> Dictionary:
	var path := _storage_path(SAVE_NAME)
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or int(parsed.get("version", -1)) not in [1, SAVE_FORMAT]:
		return {}
	if not parsed.get("flags") is Dictionary:
		return {}
	if str(parsed.get("location", "")) not in ["intro", APARTMENT]:
		return {}
	if not parsed.get("player_x") is float and not parsed.get("player_x") is int:
		return {}
	return parsed


func has_save() -> bool:
	return not _read_save().is_empty()


func save_game() -> bool:
	if not _ensure_storage():
		return false
	var path := _storage_path(SAVE_NAME)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({
		"version": SAVE_FORMAT,
		"location": location,
		"apartment_room": apartment_room,
		"flags": flags,
		"player_x": player_x,
		"progress": progress(),
		"game_cash": game_cash,
		"work": work,
		"artist_orders": artist_orders
	}, "\t"))
	file.flush()
	var written := file.get_error() == OK
	file.close()
	return written and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK


func load_game() -> bool:
	var saved := _read_save()
	if saved.is_empty():
		return false
	location = str(saved.location)
	apartment_room = str(saved.get("apartment_room", INITIAL_ROOM))
	flags = saved.flags.duplicate()
	player_x = float(saved.player_x)
	if location == APARTMENT and (not saved.has("apartment_room") or (int(saved.version) == 1 and apartment_room == "hallway")):
		player_x = INITIAL_X
	game_cash = int(saved.get("game_cash", 0))
	work = _read_work(saved.get("work", {}))
	_artist_dialogues.clear()
	artist_orders = _read_artist_orders(saved.get("artist_orders"))
	for id in artist_orders.keys():
		recover_artist_payment(id)
	recover_work_receipt()
	flags["apartment_exit_unlocked"] = has_flag("rent_notice_read") and has_flag("refrigerator_checked")
	state_changed.emit()
	return true


func _read_work(value: Variant) -> Dictionary:
	if not value is Dictionary or value.is_empty():
		return {}
	var id: Variant = value.get("request_id")
	if not id is String or not id.begins_with("desk-") or id.length() != 37 \
			or not id.substr(5).is_valid_hex_number(false) \
			or not value.get("reviewed") is bool or not value.get("rewarded") is bool \
			or value.get("decision") not in ["", "reference", "statement"]:
		return {}
	if value.rewarded:
		var txid: Variant = value.get("txid")
		if not value.reviewed or not txid is String or txid.length() != 64 \
				or not txid.is_valid_hex_number(false):
			return {}
	elif value.decision != "":
		return {}
	return value


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_storage_path(SETTINGS_NAME)) == OK:
		settings.fullscreen = bool(config.get_value("display", "fullscreen", false))
		settings.reduced_motion = bool(config.get_value("accessibility", "reduced_motion", false))


func update_setting(key: String, value: bool) -> void:
	if not settings.has(key):
		return
	settings[key] = value
	if key == "fullscreen":
		apply_display_settings()
	if _ensure_storage():
		var config := ConfigFile.new()
		config.set_value("display", "fullscreen", settings.fullscreen)
		config.set_value("accessibility", "reduced_motion", settings.reduced_motion)
		config.save(_storage_path(SETTINGS_NAME))
	settings_changed.emit()


func apply_display_settings() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func accept_work() -> bool:
	if not work.is_empty() or not has_flag("rent_notice_read"):
		return false
	return _save_work({"request_id": "desk-" + Crypto.new().generate_random_bytes(16).hex_encode(),
		"reviewed": false, "rewarded": false, "decision": ""})


func review_work_at_desk() -> void:
	if not work.is_empty() and not work.get("reviewed", false):
		_save_work(work.merged({"reviewed": true}, true))


func recover_work_receipt() -> bool:
	if not work.get("reviewed", false) or work.get("rewarded", false):
		return false
	var receipt := WalletAdapter.receipt_request(str(work.get("request_id", "")))
	if receipt.get("status") != "confirmed" or receipt.get("amount_zat") != WORK_AMOUNT_ZAT:
		return false
	return _save_work(work.merged({"rewarded": true, "txid": receipt.txid}, true), 1)


func choose_work_disclosure(decision: String) -> bool:
	if not work.get("rewarded", false) or work.get("decision", "") != "" \
			or decision not in ["reference", "statement"]:
		return false
	return _save_work(work.merged({"decision": decision}, true))


func _on_work_receipt(request_id: String, _txid: String, _amount_zat: int) -> void:
	for id in artist_orders.keys():
		if artist_orders[id].request_id == request_id:
			recover_artist_payment(id)
			return
	if request_id == work.get("request_id", ""):
		recover_work_receipt()


func _save_work(next: Dictionary, reward: int = 0) -> bool:
	var previous := work
	work = next
	game_cash += reward
	if not save_game():
		work = previous
		game_cash -= reward
		return false
	state_changed.emit()
	return true


func artist_order(id: String) -> Dictionary:
	return artist_orders.get(id, {"status": "AVAILABLE"}).duplicate()


func artist_transition(id: String, target: String) -> bool:
	if not ArtistCatalog.ORDERS.has(id):
		return false
	var order := artist_order(id)
	match target:
		"ACCEPTED":
			if order.status != "AVAILABLE":
				return false
			var nonce := Crypto.new().generate_random_bytes(16)
			if nonce.size() != 16:
				return false
			order = {"request_id": "art-" + id + "-" + nonce.hex_encode()}
		"DRAWING":
			if order.status not in ["ACCEPTED", "FAILED"]:
				return false
			order.group = 0
			order.point = 0
			order.seconds = float(ArtistCatalog.ORDERS[id].seconds)
			order.started = false
		"SUBMITTED":
			if order.status != "COMPLETED":
				return false
		"APPROVED":
			if order.status != "SUBMITTED":
				return false
		_:
			return false
	order.status = target
	return _save_artist(id, order)


func artist_checkpoint(id: String, group: int, point: int, seconds: float, started: bool) -> bool:
	var order := artist_order(id)
	if order.status != "DRAWING":
		return false
	var paths: Array = ArtistCatalog.PATHS[id]
	if group < 0 or group > paths.size() or point < 0 or not is_finite(seconds) \
			or seconds < 0.0 or seconds > float(order.seconds) or (order.started and not started):
		return false
	if group == paths.size():
		if point != 0:
			return false
	elif point >= paths[group].size():
		return false
	var before := _artist_anchor_count(paths, int(order.group), int(order.point))
	var after := _artist_anchor_count(paths, group, point)
	if after < before or after > before + 1:
		return false
	order.merge({"group": group, "point": point, "seconds": maxf(seconds, 0), "started": started}, true)
	if group == ArtistCatalog.PATHS[id].size():
		order.status = "COMPLETED"
		order.completed_at = Time.get_unix_time_from_system()
	elif ArtistCatalog.ORDERS[id].seconds > 0 and seconds <= 0:
		order.status = "FAILED"
	return _save_artist(id, order)


func _artist_anchor_count(paths: Array, group: int, point: int) -> int:
	for index in group:
		point += paths[index].size()
	return point


func issue_artist_payment(id: String) -> Dictionary:
	var order := artist_order(id)
	if order.status not in ["APPROVED", "PAYMENT_PENDING"]:
		return {"status": "failed", "reason": "order_not_approved"}
	var result := await WalletAdapter.create_receipt_request(order.request_id,
		ArtistCatalog.ORDERS[id].amount, ARTIST_CONFIRMATIONS)
	var current := artist_order(id)
	if current.get("request_id") != order.request_id:
		return {"status": "unavailable", "reason": "order_changed"}
	if result.has("address") and current.status == "APPROVED":
		current.status = "PAYMENT_PENDING"
		if not _save_artist(id, current):
			return {"status": "unavailable", "reason": "storage"}
	return result


func check_artist_payment(id: String, txid: String = "") -> Dictionary:
	var order := artist_order(id)
	if order.status not in ["PAYMENT_PENDING", "PAID"]:
		return {"status": "failed", "reason": "order_not_pending"}
	var receipt := WalletAdapter.receipt_request(order.request_id)
	if txid.is_empty() and receipt.get("status") == "pending" and receipt.get("txid", "").is_empty():
		var history := await WalletAdapter.incoming_transactions(100)
		if history.status != "available":
			return history
		var candidates := {}
		for entry in history.receipts:
			if entry.shielded and entry.address == receipt.address and entry.status != "failed":
				candidates[entry.txid] = candidates.get(entry.txid, 0) + entry.amount_zat
		for candidate in candidates:
			if candidates[candidate] == ArtistCatalog.ORDERS[id].amount:
				if not txid.is_empty():
					return {"status": "failed", "reason": "ambiguous_history"}
				txid = candidate
	var current := artist_order(id)
	if current.get("request_id") != order.request_id:
		return {"status": "unavailable", "reason": "order_changed"}
	var result := await WalletAdapter.check_receipt_request(order.request_id, txid)
	if result.status == "confirmed":
		recover_artist_payment(id)
	return result


func recover_artist_payment(id: String) -> bool:
	var order := artist_order(id)
	if order.status not in ["APPROVED", "PAYMENT_PENDING"]:
		return false
	var receipt := WalletAdapter.receipt_request(order.request_id)
	if receipt.get("status") != "confirmed" or receipt.get("amount_zat") != ArtistCatalog.ORDERS[id].amount:
		return false
	order.merge({"status": "PAID", "txid": receipt.txid}, true)
	return _save_artist(id, order)


func _save_artist(id: String, next: Dictionary) -> bool:
	var previous: Variant = artist_orders.get(id)
	artist_orders[id] = next
	if not save_game():
		if previous == null:
			artist_orders.erase(id)
		else:
			artist_orders[id] = previous
		return false
	state_changed.emit()
	if previous == null or previous.status != next.status:
		_artist_dialogues.append(ART_EVENTS[next.status])
		artist_dialogue_requested.emit()
	return true


func _read_artist_orders(value: Variant) -> Dictionary:
	var restored := {}
	if not value is Dictionary:
		return restored
	for id in ArtistCatalog.ORDERS:
		var entry: Variant = value.get(id)
		if not entry is Dictionary:
			continue
		var request_id: Variant = entry.get("request_id")
		var prefix: String = "art-" + id + "-"
		if not request_id is String or not request_id.begins_with(prefix) \
				or request_id.length() != prefix.length() + 32 \
				or not request_id.substr(prefix.length()).is_valid_hex_number(false) \
				or not entry.get("status") in ArtistCatalog.LABELS or entry.status == "AVAILABLE":
			continue
		if entry.status == "DRAWING":
			var group: Variant = entry.get("group")
			var point: Variant = entry.get("point")
			var seconds: Variant = entry.get("seconds")
			if not _whole_between(group, 0, ArtistCatalog.PATHS[id].size() - 1) \
					or not _whole_between(point, 0, ArtistCatalog.PATHS[id][int(group)].size() - 1) \
					or not (seconds is int or seconds is float) or not is_finite(seconds) \
					or seconds < 0 or seconds > ArtistCatalog.ORDERS[id].seconds or not entry.get("started") is bool:
				continue
		if entry.status == "PAID":
			var hash: Variant = entry.get("txid")
			if not hash is String or hash.length() != 64 or not hash.is_valid_hex_number(false):
				continue
		restored[id] = entry
	return restored


func _whole_between(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)


func take_artist_dialogues() -> Array[String]:
	var events := _artist_dialogues.duplicate()
	_artist_dialogues.clear()
	return events
