extends Control

signal close_requested

var fullscreen: CheckButton
var reduced_motion: CheckButton


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer()
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	panel.custom_minimum_size.x = 480
	center.add_child(panel)
	var content := UiStyle.vbox(18)
	panel.add_child(UiStyle.margin(content))
	content.add_child(UiStyle.label("Настройки", 32))
	fullscreen = CheckButton.new()
	fullscreen.text = "Полноэкранный режим"
	fullscreen.button_pressed = GameState.settings.fullscreen
	fullscreen.toggled.connect(func(value: bool): GameState.update_setting("fullscreen", value))
	content.add_child(fullscreen)
	reduced_motion = CheckButton.new()
	reduced_motion.text = "Уменьшить анимацию"
	reduced_motion.button_pressed = GameState.settings.reduced_motion
	reduced_motion.toggled.connect(func(value: bool): GameState.update_setting("reduced_motion", value))
	content.add_child(reduced_motion)
	var back := UiStyle.button("Назад")
	back.pressed.connect(func(): close_requested.emit())
	content.add_child(back)
	hide()
