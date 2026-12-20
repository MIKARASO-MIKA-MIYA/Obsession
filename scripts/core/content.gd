class_name StoryContent
extends RefCounted


static func read_dictionary(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Invalid story content: %s" % path)
		return {}
	return _localize(data)


static func register_english() -> void:
	var messages: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/en.json"))
	if not messages is Dictionary:
		push_error("Invalid English translation catalog.")
		return
	var english := Translation.new()
	english.locale = "en"
	for source in messages:
		english.add_message(source, messages[source])
	TranslationServer.add_translation(english)


static func text(source: String) -> String:
	return String(TranslationServer.translate(source))


static func _localize(value: Variant) -> Variant:
	if value is String:
		return text(value)
	if value is Array:
		for index in value.size():
			value[index] = _localize(value[index])
	elif value is Dictionary:
		for key in value:
			value[key] = _localize(value[key])
	return value
