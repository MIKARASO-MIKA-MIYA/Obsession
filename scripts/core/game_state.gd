extends Node

signal state_changed
signal settings_changed

const SAVE_FORMAT := 2
const APARTMENT := "apartment"
const INITIAL_ROOM := "bedroom"
const INITIAL_X := 220.0
const SAVE_NAME := "progress.json"
const SETTINGS_NAME := "settings.cfg"

var location := "intro"
var apartment_room := INITIAL_ROOM
var flags: Dictionary = {}
var player_x := INITIAL_X
var controls_hint_pending := false
var game_cash := 0
var settings := {"fullscreen": false, "reduced_motion": false}
var storage_directory := "user://"


func _ready() -> void:
	var test_directory := OS.get_environment("ZBW_TEST_DATA_DIR")
	if not test_directory.is_empty():
		storage_directory = test_directory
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
		"game_cash": game_cash
	}, "\t"))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK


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
	flags["apartment_exit_unlocked"] = has_flag("rent_notice_read") and has_flag("refrigerator_checked")
	state_changed.emit()
	return true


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
