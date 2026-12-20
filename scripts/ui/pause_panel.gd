extends Control

signal resume_requested
signal settings_requested
signal menu_requested

var resume_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.34)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.quiet_panel(0.91)
	panel.custom_minimum_size.x = 340
	center.add_child(panel)
	var content := UiStyle.vbox(8)
	panel.add_child(UiStyle.margin(content, 10))
	content.add_child(MenuStyle.heading(StoryContent.text("Пауза"), "Esc", 27))
	content.add_child(MenuStyle.rule())
	resume_button = UiStyle.quiet_button(StoryContent.text("Продолжить"), 16)
	resume_button.pressed.connect(func(): resume_requested.emit())
	content.add_child(resume_button)
	var settings := UiStyle.quiet_button(StoryContent.text("Настройки"), 16)
	settings.pressed.connect(func(): settings_requested.emit())
	content.add_child(settings)
	var menu := UiStyle.quiet_button(StoryContent.text("Сохранить и выйти в меню"), 16)
	menu.pressed.connect(func(): menu_requested.emit())
	content.add_child(menu)
	var buttons: Array[Button] = [resume_button, settings, menu]
	MenuStyle.link_focus(buttons)
	visibility_changed.connect(_focus_resume)
	hide()


func _focus_resume() -> void:
	if visible and is_instance_valid(resume_button):
		resume_button.grab_focus()
