class_name ApartmentItem
extends Node2D

var config: Dictionary
var art: Sprite2D


func configure(value: Dictionary) -> void:
	config = value
	name = str(config.id).capitalize()
	position = Vector2(float(config.position[0]), float(config.position[1]))
	art = Sprite2D.new()
	art.texture = load(str(config.texture))
	if art.texture:
		var requested := Vector2(float(config.size[0]), float(config.size[1]))
		art.scale = requested / art.texture.get_size()
	add_child(art)


func distance_to(x: float) -> float:
	return absf(x - float(config.interaction_x))


func in_range(x: float) -> bool:
	return distance_to(x) <= float(config.range)


func set_highlight(selected: bool) -> void:
	art.modulate = Color(1.18, 1.15, 1.05) if selected else Color.WHITE


func dialogue_id() -> String:
	if GameState.conditions_met(config.get("conditions", {})):
		return str(config.dialogue)
	return str(config.get("locked_dialogue", ""))
