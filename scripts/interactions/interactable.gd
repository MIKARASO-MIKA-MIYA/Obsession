class_name ApartmentItem
extends Node2D

var config: Dictionary


func configure(value: Dictionary) -> void:
	config = value
	name = str(config.id).capitalize()
	var marker_position: Array = config.marker_position
	position = Vector2(marker_position[0], marker_position[1])
	hide()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 7.0, UiStyle.INK, true, -1.0, true)
	draw_arc(Vector2.ZERO, 6.0, 0.0, TAU, 24, UiStyle.AMBER, 1.5, true)
	draw_circle(Vector2.ZERO, 2.0, UiStyle.AMBER, true, -1.0, true)


func distance_to(x: float) -> float:
	return absf(x - float(config.interaction_x))


func in_range(x: float) -> bool:
	return distance_to(x) <= float(config.range)


func set_highlight(selected: bool) -> void:
	visible = selected


func dialogue_id() -> String:
	if GameState.conditions_met(config.get("conditions", {})):
		return str(config.dialogue)
	return str(config.get("locked_dialogue", ""))
