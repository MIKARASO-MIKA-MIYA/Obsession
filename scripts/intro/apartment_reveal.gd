extends CanvasLayer

var blackout: ColorRect
var player: Node
var player_was_processing := false


func _ready() -> void:
	name = "PrologueReveal"
	layer = 100
	blackout = ColorRect.new()
	blackout.color = Color.BLACK
	blackout.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blackout)
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().scene_changed.connect(_reveal, CONNECT_ONE_SHOT)


func _reveal() -> void:
	var apartment := get_tree().current_scene
	reparent(apartment)
	player = apartment.get_node_or_null("Characters/Player")
	if player:
		player_was_processing = player.is_processing()
		player.set_process(false)
	var tween := create_tween()
	tween.tween_interval(0.15)
	tween.tween_property(blackout, "modulate:a", 0.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_finish_reveal)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _finish_reveal() -> void:
	if is_instance_valid(player):
		player.set_process(player_was_processing)
	queue_free()
