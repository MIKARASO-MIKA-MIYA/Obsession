class_name StoryContent
extends RefCounted


static func read_dictionary(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Invalid story content: %s" % path)
		return {}
	return data
