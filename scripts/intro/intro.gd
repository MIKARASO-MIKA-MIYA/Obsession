extends Control

var lines: Array = []
var line_index := 0
var line_label: Label
var transition_running := false
var fade: Tween


func _ready() -> void:
	lines = StoryContent.read_dictionary("res://data/intro.json").get("lines", [])
	var black := ColorRect.new()
	black.color = Color("#111415")
	add_child(black)
	UiStyle.full_rect(black)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var box := UiStyle.vbox(30)
	box.custom_minimum_size.x = 660
	center.add_child(box)
	line_label = UiStyle.wrapped_label("", 30)
	line_label.custom_minimum_size = Vector2(650, 130)
	line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(line_label)
	var actions := UiStyle.hbox()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(actions)
	var next := UiStyle.button("Далее  [E]", true)
	next.name = "NextButton"
	next.pressed.connect(advance)
	actions.add_child(next)
	var skip := UiStyle.button("Пропустить вступление")
	skip.name = "SkipButton"
	skip.pressed.connect(finish)
	actions.add_child(skip)
	_show_line()


func _show_line() -> void:
	if line_index >= lines.size():
		finish()
		return
	line_label.text = str(lines[line_index])
	if fade and fade.is_valid():
		fade.kill()
	line_label.modulate.a = 1.0 if GameState.settings.reduced_motion else 0.0
	if not GameState.settings.reduced_motion:
		fade = create_tween()
		fade.tween_property(line_label, "modulate:a", 1.0, 0.6)


func advance() -> void:
	if transition_running:
		return
	line_index += 1
	_show_line()


func finish() -> void:
	if transition_running:
		return
	transition_running = true
	GameState.complete_intro()
	if not GameState.settings.reduced_motion:
		var transition := create_tween()
		transition.tween_property(self, "modulate:a", 0.0, 0.5)
		await transition.finished
	get_tree().change_scene_to_file("res://scenes/locations/apartment.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		advance()
