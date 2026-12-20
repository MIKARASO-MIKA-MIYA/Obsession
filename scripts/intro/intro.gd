extends Control

const Score = preload("res://scripts/art/score.gd")

const APARTMENT := "res://scenes/locations/apartment.tscn"
const ApartmentReveal = preload("res://scripts/intro/apartment_reveal.gd")

const FADE_IN := 1.2
const FADE_OUT := 1.0
const BLOCK_GAP := 0.5
const DRAMATIC_GAP := 2.5
const TITLE_GAP := 3.0
const TITLE_FADE_IN := 1.7
const TITLE_HOLD := 3.2
const TITLE_FADE_OUT := 1.3

enum Phase { BLOCK, BLOCK_OUT, GAP, TITLE, TITLE_OUT, FINISHING }

@onready var line_label: Label = $Monologue
@onready var title_card: VBoxContainer = $TitleCenter/TitleCard
@onready var title_label: Label = $TitleCenter/TitleCard/Title
@onready var chapter_label: Label = $TitleCenter/TitleCard/Chapter
@onready var vibration: AudioStreamPlayer = $Vibration

var lines: Array = []
var line_index := 0
var dramatic_pause_after := 6
var phase := Phase.BLOCK
var transition_running := false
var timeline: Tween


func _ready() -> void:
	Score.play(self, Score.FIRST_LIGHT, -18.0)
	var content := StoryContent.read_dictionary("res://data/intro.json")
	lines = content.get("lines", [])
	dramatic_pause_after = int(content.get("dramatic_pause_after", 6))
	title_label.text = str(content.get("title", ""))
	chapter_label.text = str(content.get("chapter", ""))
	var audio_path := str(content.get("vibration_audio", ""))
	if not audio_path.is_empty() and ResourceLoader.exists(audio_path, "AudioStream"):
		vibration.stream = load(audio_path) as AudioStream
	resized.connect(_resize_typography)
	_resize_typography()
	if lines.is_empty():
		_show_title()
	else:
		_show_line()


func _resize_typography() -> void:
	var factor := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.35, 1.25)
	line_label.add_theme_font_size_override("font_size", roundi(50.0 * factor))
	line_label.add_theme_constant_override("line_spacing", roundi(10.0 * factor))
	title_label.add_theme_font_size_override("font_size", roundi(86.0 * factor))
	chapter_label.add_theme_font_size_override("font_size", roundi(34.0 * factor))
	title_card.add_theme_constant_override("separation", roundi(16.0 * factor))


func reading_seconds(text: String) -> float:
	return maxf(2.6, 1.1 + float(text.length()) / 15.0)


func _motion(seconds: float) -> float:
	return 0.0 if GameState.settings.reduced_motion else seconds


func _cancel_timeline() -> void:
	if timeline and timeline.is_valid():
		timeline.kill()


func _new_timeline() -> void:
	_cancel_timeline()
	timeline = create_tween()


func _fade(target: CanvasItem, alpha: float, duration: float) -> void:
	timeline.tween_property(target, "modulate:a", alpha, _motion(duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _show_line() -> void:
	phase = Phase.BLOCK
	line_label.text = str(lines[line_index])
	line_label.modulate.a = 0.0
	line_label.show()
	title_card.hide()
	_new_timeline()
	_fade(line_label, 1.0, FADE_IN)
	timeline.tween_interval(reading_seconds(line_label.text))
	timeline.finished.connect(_leave_line)


func advance() -> void:
	if phase == Phase.BLOCK:
		_leave_line()
	elif phase == Phase.TITLE:
		_leave_title()


func _leave_line() -> void:
	if phase != Phase.BLOCK:
		return
	phase = Phase.BLOCK_OUT
	_new_timeline()
	_fade(line_label, 0.0, FADE_OUT)
	timeline.finished.connect(_begin_gap)


func _begin_gap() -> void:
	phase = Phase.GAP
	line_label.hide()
	var gap := BLOCK_GAP
	if line_index == lines.size() - 1:
		gap = TITLE_GAP
	elif line_index + 1 == dramatic_pause_after:
		gap = DRAMATIC_GAP
	_new_timeline()
	timeline.tween_interval(gap)
	timeline.finished.connect(_next_block)


func _next_block() -> void:
	line_index += 1
	if line_index >= lines.size():
		_show_title()
	else:
		_show_line()


func _show_title() -> void:
	phase = Phase.TITLE
	line_label.hide()
	title_card.modulate.a = 0.0
	title_card.show()
	_new_timeline()
	_fade(title_card, 1.0, TITLE_FADE_IN)
	timeline.tween_interval(TITLE_HOLD)
	timeline.finished.connect(_leave_title)


func _leave_title() -> void:
	if phase != Phase.TITLE:
		return
	phase = Phase.TITLE_OUT
	_new_timeline()
	_fade(title_card, 0.0, TITLE_FADE_OUT)
	timeline.finished.connect(_play_vibration)


func _play_vibration() -> void:
	transition_running = true
	phase = Phase.FINISHING
	title_card.hide()
	_new_timeline()
	if vibration.stream:
		vibration.play()
		timeline.tween_interval(vibration.stream.get_length())
	else:
		timeline.tween_interval(BLOCK_GAP)
	timeline.finished.connect(_enter_apartment)


func finish() -> void:
	if transition_running:
		return
	transition_running = true
	phase = Phase.FINISHING
	_cancel_timeline()
	if GameState.settings.reduced_motion:
		_enter_apartment()
		return
	_new_timeline()
	timeline.set_parallel()
	_fade(line_label, 0.0, 0.25)
	_fade(title_card, 0.0, 0.25)
	timeline.finished.connect(_enter_apartment)


func _enter_apartment() -> void:
	GameState.complete_intro()
	var tree := get_tree()
	var reveal: CanvasLayer
	if not GameState.settings.reduced_motion:
		reveal = ApartmentReveal.new()
		tree.root.add_child(reveal)
	var error := tree.change_scene_to_file(APARTMENT)
	if error != OK and is_instance_valid(reveal):
		reveal.queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		advance()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if key == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			finish()
		elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			advance()
