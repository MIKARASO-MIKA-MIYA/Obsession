extends Control

const Score = preload("res://scripts/art/score.gd")

const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const NewGamePanel = preload("res://scripts/ui/new_game_panel.gd")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const ACTIVE := Color("#e9dbbe")
const INACTIVE := Color("#a5a69d")
const MARKER_OFFSET := 22.0

@onready var composition: Control = $Composition
@onready var selection_marker: TextureRect = $Composition/SelectionMarker
@onready var selection_shade: TextureRect = $Composition/SelectionShade
@onready var new_game_button: Button = $Composition/NewGameButton
@onready var continue_button: Button = $Composition/ContinueButton
@onready var settings_button: Button = $Composition/SettingsButton
@onready var exit_button: Button = $Composition/ExitButton

var settings_panel: Control
var confirmation_panel: Control
var menu_buttons: Array[Button] = []
var selected_button: Button
var marker_tween: Tween


func _ready() -> void:
	Score.play(self, Score.AFTER_HOURS, -11.0)
	menu_buttons = [new_game_button, continue_button, settings_button, exit_button]
	new_game_button.pressed.connect(_new_game)
	continue_button.pressed.connect(_continue_game)
	settings_button.pressed.connect(_open_settings)
	exit_button.pressed.connect(func(): get_tree().quit())
	continue_button.disabled = not GameState.has_save()
	for button in menu_buttons:
		button.text = StoryContent.text(button.text)
		button.focus_entered.connect(_select.bind(button))
		button.mouse_entered.connect(_focus_hovered.bind(button))
	settings_panel = SettingsPanel.new()
	add_child(settings_panel)
	settings_panel.close_requested.connect(_close_settings)
	confirmation_panel = NewGamePanel.new()
	add_child(confirmation_panel)
	confirmation_panel.confirmed.connect(_begin)
	confirmation_panel.canceled.connect(_close_confirmation)
	_configure_menu_focus(true)
	resized.connect(_layout_composition)
	_layout_composition()
	_select(new_game_button, false)
	new_game_button.grab_focus()


func _layout_composition() -> void:
	var factor := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	composition.scale = Vector2.ONE * factor
	composition.position = (size - DESIGN_SIZE * factor) * 0.5


func _configure_menu_focus(enabled: bool) -> void:
	var available: Array[Button] = []
	for button in menu_buttons:
		button.focus_mode = Control.FOCUS_ALL if enabled and not button.disabled else Control.FOCUS_NONE
		if button.focus_mode == Control.FOCUS_ALL:
			available.append(button)
	MenuStyle.link_focus(available)


func _focus_hovered(button: Button) -> void:
	if not button.disabled and not settings_panel.visible and not confirmation_panel.visible:
		button.grab_focus()


func _select(button: Button, animate: bool = true) -> void:
	if button.disabled or selected_button == button:
		return
	selected_button = button
	for item in menu_buttons:
		item.add_theme_color_override("font_color", ACTIVE if item == button else INACTIVE)
	var marker_target := Vector2(
		button.position.x - MARKER_OFFSET,
		button.position.y + (button.size.y - selection_marker.size.y) * 0.5
	)
	var shade_target := button.position - Vector2(12.0, 2.0)
	selection_shade.size = button.size + Vector2(24.0, 4.0)
	if marker_tween and marker_tween.is_valid():
		marker_tween.kill()
	if animate and not GameState.settings.reduced_motion:
		marker_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		marker_tween.tween_property(selection_marker, "position", marker_target, 0.14)
		marker_tween.tween_property(selection_shade, "position", shade_target, 0.14)
	else:
		selection_marker.position = marker_target
		selection_shade.position = shade_target


func _new_game() -> void:
	if GameState.has_save():
		_select(new_game_button, false)
		_configure_menu_focus(false)
		confirmation_panel.open()
	else:
		_begin()


func _close_confirmation() -> void:
	confirmation_panel.hide()
	_configure_menu_focus(true)
	new_game_button.grab_focus()


func _begin() -> void:
	GameState.begin_new_game()
	get_tree().change_scene_to_file("res://scenes/intro/intro.tscn")


func _continue_game() -> void:
	if GameState.load_game():
		var target := "res://scenes/intro/intro.tscn" if GameState.location == "intro" else "res://scenes/locations/apartment.tscn"
		get_tree().change_scene_to_file(target)
	else:
		continue_button.disabled = true
		_configure_menu_focus(true)
		new_game_button.grab_focus()


func _open_settings() -> void:
	_select(settings_button, false)
	_configure_menu_focus(false)
	settings_panel.show()
	settings_panel.fullscreen.grab_focus()


func _close_settings() -> void:
	settings_panel.hide()
	_configure_menu_focus(true)
	selected_button.grab_focus()


func _input(event: InputEvent) -> void:
	if not (event.is_action_pressed("pause_game") or event.is_action_pressed("ui_cancel")):
		return
	if confirmation_panel.visible:
		_close_confirmation()
	elif settings_panel.visible:
		_close_settings()
	else:
		return
	get_viewport().set_input_as_handled()
