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
const SAVE_BACKUP := "progress.previous.json"
const SETTINGS_NAME := "settings.cfg"
const ArtistCatalog = preload("res://scripts/artist/catalog.gd")
const WalletReceiptRules = preload("res://scripts/wallet/wallet_receipts.gd")
const ARTIST_CONFIRMATIONS := 10
const APPROVED_ARTIST_STATUSES := ["APPROVED", "PAYMENT_PENDING", "PAID"]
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
var settings := {"language": "ru", "fullscreen": false, "reduced_motion": false, "dialogue_speed": 40, "volume": 0.8, "music_volume": 0.8, "effects_volume": 1.0, "show_controls": true}
const ARRIVAL_MINUTES := 17.0 * 60.0 + 35.0
var apartment_minutes := ARRIVAL_MINUTES
var storage_directory := "user://"
var loaded_backup := false


func _ready() -> void:
	var test_directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if not test_directory.is_empty():
		storage_directory = test_directory
	WalletAdapter.receipt_confirmed.connect(_on_work_receipt)
	StoryContent.register_english()
	load_settings()
	_apply_volume()
	for entry in [["move_left", KEY_LEFT], ["move_right", KEY_RIGHT]]:
		var arrow := InputEventKey.new()
		arrow.device = -1
		arrow.physical_keycode = entry[1]
		if not InputMap.action_has_event(entry[0], arrow):
			InputMap.action_add_event(entry[0], arrow)
	if not DisplayServer.get_name() == "headless":
		apply_display_settings()


func begin_new_game() -> void:
	location = "intro"
	controls_hint_pending = false
	apartment_room = INITIAL_ROOM
	flags.clear()
	player_x = INITIAL_X
	game_cash = 0
	apartment_minutes = ARRIVAL_MINUTES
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
	if key == "apartment_exit_unlocked":
		return apartment_inspected() and has_approved_artwork()
	return bool(flags.get(key, false))


func set_flag(key: String, value: bool = true) -> void:
	if key == "episode_completed" and value and not _valid_chapter_end():
		return
	if has_flag(key) == value and flags.has(key):
		return
	flags[key] = value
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
			"finish_without_approval":
				if apartment_inspected() and not has_approved_artwork():
					flags["episode_ended_without_approval"] = true
					set_flag("episode_completed")
			"review_work_at_desk":
				review_work_at_desk()
			"unlock_location":
				set_flag("location_%s_unlocked" % str(event.get("location", "")))


func location_available(id: String, initial: bool = false) -> bool:
	return initial or id == location or has_flag("location_%s_unlocked" % id)


func _valid_chapter_end() -> bool:
	return apartment_inspected() and (has_approved_artwork() or has_flag("episode_ended_without_approval"))


func apartment_inspected() -> bool:
	return progress() == 2


func has_approved_artwork() -> bool:
	for order in artist_orders.values():
		if order.status in APPROVED_ARTIST_STATUSES:
			return true
	return false


func chapter_goal() -> String:
	if has_approved_artwork():
		return StoryContent.text("Прихожая · завершить главу у входной двери")
	var hint := active_artist_hint()
	return hint if not hint.is_empty() else StoryContent.text("Кабинет · найти заказ в Obsidian Arts")


func progress() -> int:
	var completed := int(has_flag("rent_notice_read")) + int(has_flag("refrigerator_checked"))
	return completed


func _storage_path(file_name: String) -> String:
	return storage_directory.path_join(file_name)


func _ensure_storage() -> bool:
	var absolute_path := ProjectSettings.globalize_path(storage_directory)
	return DirAccess.make_dir_recursive_absolute(absolute_path) == OK or DirAccess.dir_exists_absolute(absolute_path)


func _read_save() -> Dictionary:
	var current := _decode_save(FileAccess.get_file_as_string(_storage_path(SAVE_NAME)))
	if not current.is_empty():
		return current
	return _decode_save(FileAccess.get_file_as_string(_storage_path(SAVE_BACKUP)))


func _decode_save(content: String) -> Dictionary:
	if content.is_empty() or content.length() > 1048576:
		return {}
	var parsed: Variant = JSON.parse_string(content)
	if not parsed is Dictionary or not _whole_between(parsed.get("version"), 1, SAVE_FORMAT):
		return {}
	if not parsed.get("flags") is Dictionary or parsed.get("location") not in ["intro", APARTMENT]:
		return {}
	for value in parsed.flags.values():
		if not value is bool:
			return {}
	var player: Variant = parsed.get("player_x")
	if not (player is int or player is float) or not is_finite(player):
		return {}
	var cash: Variant = parsed.get("game_cash", 0)
	if not _whole_between(cash, 0, 1_000_000_000):
		return {}
	if not parsed.get("apartment_room", INITIAL_ROOM) is String:
		return {}
	return parsed


func has_save() -> bool:
	return not _read_save().is_empty()


func save_game() -> bool:
	if not _ensure_storage():
		return false
	var path := _storage_path(SAVE_NAME)
	var previous := FileAccess.get_file_as_string(path)
	var content := JSON.stringify({
		"version": SAVE_FORMAT,
		"location": location,
		"apartment_room": apartment_room,
		"flags": flags,
		"player_x": player_x,
		"progress": progress(),
		"game_cash": game_cash,
		"work": work,
		"artist_orders": artist_orders,
		"apartment_minutes": apartment_minutes
	}, "\t")
	# Keep a complete known-good predecessor. An invalid primary never replaces it.
	if not _decode_save(previous).is_empty() and not _write_save(_storage_path(SAVE_BACKUP), previous):
		return false
	return _write_save(path, content)


func _write_save(path: String, content: String) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.flush()
	var written := file.get_error() == OK
	file.close()
	return written and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK


func load_game() -> bool:
	var saved := _decode_save(FileAccess.get_file_as_string(_storage_path(SAVE_NAME)))
	loaded_backup = saved.is_empty()
	if loaded_backup:
		saved = _decode_save(FileAccess.get_file_as_string(_storage_path(SAVE_BACKUP)))
	if saved.is_empty():
		return false
	location = str(saved.location)
	apartment_room = str(saved.get("apartment_room", INITIAL_ROOM))
	flags = saved.flags.duplicate()
	player_x = float(saved.player_x)
	if location == APARTMENT and (not saved.has("apartment_room") or (int(saved.version) == 1 and apartment_room == "hallway")):
		player_x = INITIAL_X
	game_cash = int(saved.get("game_cash", 0))
	var saved_minutes: Variant = saved.get("apartment_minutes", ARRIVAL_MINUTES)
	apartment_minutes = fposmod(float(saved_minutes), 1440.0) if (saved_minutes is float or saved_minutes is int) and is_finite(float(saved_minutes)) else ARRIVAL_MINUTES
	work = _read_work(saved.get("work", {}))
	_artist_dialogues.clear()
	artist_orders = _read_artist_orders(saved.get("artist_orders"))
	flags.erase("apartment_exit_unlocked")
	var reopened := has_flag("episode_completed") and not _valid_chapter_end()
	if reopened:
		flags["episode_completed"] = false
	if (reopened or artist_orders != saved.get("artist_orders", {})) and not loaded_backup:
		save_game()
	recover_work_receipt()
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
		var locale: Variant = config.get_value("general", "language", "ru")
		settings.language = locale if locale in ["ru", "en"] else "ru"
		settings.fullscreen = bool(config.get_value("display", "fullscreen", false))
		settings.reduced_motion = bool(config.get_value("accessibility", "reduced_motion", false))
		settings.dialogue_speed = clampi(int(config.get_value("accessibility", "dialogue_speed", 40)), 0, 90)
		settings.show_controls = bool(config.get_value("accessibility", "show_controls", true))
		settings.music_volume = clampf(float(config.get_value("audio", "music_volume", 0.8)), 0.0, 1.0)
		settings.effects_volume = clampf(float(config.get_value("audio", "effects_volume", 1.0)), 0.0, 1.0)
		settings.volume = clampf(float(config.get_value("audio", "volume", 0.8)), 0.0, 1.0)
	TranslationServer.set_locale(settings.language)


func update_setting(key: String, value: Variant) -> void:
	if not settings.has(key):
		return
	if key == "language":
		if value not in ["ru", "en"] or value == settings.language:
			return
		TranslationServer.set_locale(value)
	settings[key] = value
	if key == "fullscreen":
		apply_display_settings()
	if key in ["volume", "music_volume", "effects_volume"]:
		_apply_volume()
	if _ensure_storage():
		var config := ConfigFile.new()
		config.set_value("general", "language", settings.language)
		config.set_value("display", "fullscreen", settings.fullscreen)
		config.set_value("accessibility", "reduced_motion", settings.reduced_motion)
		config.set_value("accessibility", "dialogue_speed", settings.dialogue_speed)
		config.set_value("accessibility", "show_controls", settings.show_controls)
		config.set_value("audio", "music_volume", settings.music_volume)
		config.set_value("audio", "effects_volume", settings.effects_volume)
		config.set_value("audio", "volume", settings.volume)
		config.save(_storage_path(SETTINGS_NAME))
	settings_changed.emit()


func _apply_volume() -> void:
	var volume := float(settings.volume)
	AudioServer.set_bus_mute(0, volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	_set_audio_bus(&"Music", settings.music_volume, -8.0)
	_set_audio_bus(&"Ambience", settings.effects_volume, -4.0)
	_set_audio_bus(&"SFX", settings.effects_volume, 0.0)
	_set_audio_bus(&"UI", settings.effects_volume, 0.0)


func _set_audio_bus(name: StringName, volume: float, trim: float) -> void:
	var index := AudioServer.get_bus_index(name)
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, trim + linear_to_db(maxf(volume, 0.001)))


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


func _demo_receipt_profile() -> bool:
	return not OS.get_environment("ZBW_TEST_DATA_DIR").is_empty()


func configured_artist_confirmations() -> int:
	if not _demo_receipt_profile():
		return ARTIST_CONFIRMATIONS
	var value := OS.get_environment("ZCASH_MIN_CONFIRMATIONS").strip_edges()
	if value.is_valid_int() and value.to_int() >= 1 and value.to_int() <= 1000:
		return value.to_int()
	return ARTIST_CONFIRMATIONS


func artist_receipt_threshold(order: Dictionary) -> int:
	var depth: Variant = order.get("payment_confirmations")
	if _demo_receipt_profile() and WalletReceiptRules.whole(depth, 1, 1000):
		return int(depth)
	return ARTIST_CONFIRMATIONS


func issue_artist_payment(id: String) -> Dictionary:
	var order := artist_order(id)
	if order.get("payment_review", false):
		return {"status": "unavailable", "reason": "receipt_review"}
	if order.status == "PAYMENT_PENDING":
		return WalletAdapter.receipt_request(order.request_id)
	if order.status != "APPROVED":
		return {"status": "failed", "reason": "order_not_approved"}
	var result := await WalletAdapter.create_receipt_request(order.request_id,
		ArtistCatalog.ORDERS[id].amount, configured_artist_confirmations())
	var current := artist_order(id)
	if current.get("request_id") != order.request_id:
		return {"status": "unavailable", "reason": "order_changed"}
	if result.has("address") and current.status == "APPROVED":
		current.status = "PAYMENT_PENDING"
		current.payment_address = result.address
		if result.min_confirmations != ARTIST_CONFIRMATIONS:
			current.payment_confirmations = result.min_confirmations
		if not _save_artist(id, current):
			return {"status": "unavailable", "reason": "storage"}
	return result


func check_artist_payment(id: String, txid: String = "") -> Dictionary:
	var order := artist_order(id)
	if order.status not in ["PAYMENT_PENDING", "PAID"]:
		return {"status": "failed", "reason": "order_not_pending"}
	var receipt := WalletAdapter.receipt_request(order.request_id)
	if not _artist_receipt_matches(id, order, receipt):
		return {"status": "unavailable", "reason": "receipt_review"}
	if order.get("payment_review", false):
		var expected: Variant = order.get("txid")
		if not WalletReceiptRules.hex_string(expected, 64) or (not txid.is_empty() and txid.to_lower() != expected.to_lower()):
			return {"status": "unavailable", "reason": "receipt_review"}
		txid = expected.to_lower()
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
		current = artist_order(id)
		if current.get("request_id") != order.request_id:
			return {"status": "unavailable", "reason": "order_changed"}
		if _verified_artist_receipt(id, current).is_empty():
			return {"status": "unavailable", "reason": "receipt_review"}
		if current.status != "PAID" and not recover_artist_payment(id):
			return {"status": "unavailable", "reason": "storage"}
	return result


func _artist_receipt_matches(id: String, order: Dictionary, receipt: Dictionary) -> bool:
	return receipt.has("address") and receipt.get("amount_zat") == ArtistCatalog.ORDERS[id].amount \
		and receipt.get("min_confirmations") == artist_receipt_threshold(order) \
		and order.get("payment_address", receipt.address) == receipt.address


func _verified_artist_receipt(id: String, order: Dictionary) -> Dictionary:
	var receipt := WalletAdapter.unique_confirmed_receipt(order.request_id)
	if not _artist_receipt_matches(id, order, receipt):
		return {}
	if order.status == "PAID" or order.get("payment_review", false):
		var expected: Variant = order.get("txid")
		if not WalletReceiptRules.hex_string(expected, 64) or expected.to_lower() != receipt.txid.to_lower():
			return {}
	return receipt


func _apply_artist_receipt(order: Dictionary, receipt: Dictionary) -> void:
	order.merge({"status": "PAID", "txid": receipt.txid, "payment_address": receipt.address}, true)
	order.erase("payment_review")


func recover_artist_payment(id: String) -> bool:
	var order := artist_order(id)
	if order.status not in ["APPROVED", "PAYMENT_PENDING"]:
		return false
	var receipt := _verified_artist_receipt(id, order)
	if receipt.is_empty():
		return false
	_apply_artist_receipt(order, receipt)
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
		var event: String = ART_EVENTS[next.status]
		if next.status == "ACCEPTED" and artist_orders.size() > 1:
			var urgent_spoken := has_flag("story_seen_order_accepted_urgent") or has_flag("story_pending_order_accepted_urgent")
			if ArtistCatalog.ORDERS[id].seconds > 0 and not urgent_spoken:
				event = "order_accepted_urgent"
			elif artist_orders.size() == ArtistCatalog.ORDERS.size():
				event = "order_accepted_last"
			else:
				event = "order_accepted_again"
		elif next.status == "COMPLETED":
			var finished := 0
			for order in artist_orders.values():
				if order.status in ArtistCatalog.FINISHED:
					finished += 1
			if finished == ArtistCatalog.ORDERS.size():
				event = "drawing_completed_last"
			elif finished > 1:
				event = "drawing_completed_second"
		elif next.status == "APPROVED":
			var approved := 0
			for order in artist_orders.values():
				if order.status in APPROVED_ARTIST_STATUSES:
					approved += 1
			if approved == ArtistCatalog.ORDERS.size():
				event = "order_approved_last"
			elif approved > 1:
				event = "order_approved_second"
		request_story(event)
	return true


func _read_artist_orders(value: Variant) -> Dictionary:
	var restored := {}
	if not value is Dictionary:
		return restored
	for id in ArtistCatalog.ORDERS:
		var entry: Variant = value.get(id)
		if not entry is Dictionary:
			continue
		entry = entry.duplicate()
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
		if entry.status in APPROVED_ARTIST_STATUSES:
			var receipt := _verified_artist_receipt(id, entry)
			if not receipt.is_empty():
				_apply_artist_receipt(entry, receipt)
			elif entry.status == "PAID":
				entry.status = "PAYMENT_PENDING"
				entry.payment_review = true
		restored[id] = entry
	return restored


func _whole_between(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)


func take_artist_dialogues() -> Array[String]:
	var events := _artist_dialogues.duplicate()
	_artist_dialogues.clear()
	return events


func request_story(event: String) -> void:
	if has_flag("story_seen_" + event) or event in _artist_dialogues:
		return
	if not has_flag("story_pending_" + event):
		flags["story_pending_" + event] = true
		save_game()
	_artist_dialogues.append(event)
	artist_dialogue_requested.emit()


func restore_story_events() -> void:
	for key in flags:
		if str(key).begins_with("story_pending_") and flags[key]:
			request_story(str(key).trim_prefix("story_pending_"))


func mark_story_seen(event: String) -> void:
	flags.erase("story_pending_" + event)
	set_flag("story_seen_" + event)
	save_game()


func active_artist_hint() -> String:
	for phase in ["DRAWING", "ACCEPTED", "FAILED", "COMPLETED", "SUBMITTED", "APPROVED", "PAYMENT_PENDING"]:
		for id in ArtistCatalog.ORDERS:
			if artist_order(id).status != phase:
				continue
			match phase:
				"DRAWING", "ACCEPTED": return StoryContent.text("К мольберту · ") + StoryContent.text(ArtistCatalog.ORDERS[id].title)
				"FAILED": return StoryContent.text("К мольберту · повторить попытку")
				"COMPLETED": return StoryContent.text("К компьютеру · сдать иллюстрацию")
				"SUBMITTED": return StoryContent.text("К компьютеру · прочитать ответ")
				"APPROVED": return StoryContent.text("К компьютеру · создать запрос выплаты")
				"PAYMENT_PENDING": return StoryContent.text("Телефон [P] · проверить оплату")
	return ""


func resume_artist_after_episode() -> bool:
	if not has_flag("episode_completed") or active_artist_hint().is_empty():
		return false
	var ended_without_approval := has_flag("episode_ended_without_approval")
	flags.erase("episode_ended_without_approval")
	flags["episode_completed"] = false
	if not save_game():
		flags["episode_completed"] = true
		if ended_without_approval:
			flags["episode_ended_without_approval"] = true
		return false
	state_changed.emit()
	return true
