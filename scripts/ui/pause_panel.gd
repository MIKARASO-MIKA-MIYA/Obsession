extends Control

signal resume_requested
signal settings_requested
signal menu_requested

var resume_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.66)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := MenuStyle.panel(460)
	center.add_child(panel)
	var content := UiStyle.vbox(16)
	panel.add_child(content)
	content.add_child(MenuStyle.heading("ПАУЗА", "ESC"))
	content.add_child(MenuStyle.rule())
	resume_button = MenuStyle.button("Продолжить", true)
	resume_button.pressed.connect(func(): resume_requested.emit())
	content.add_child(resume_button)
	var settings := MenuStyle.button("Настройки")
	settings.pressed.connect(func(): settings_requested.emit())
	content.add_child(settings)
	var menu := MenuStyle.button("Сохранить и выйти в меню")
	menu.pressed.connect(func(): menu_requested.emit())
	content.add_child(menu)
	var buttons: Array[Button] = [resume_button, settings, menu]
	MenuStyle.link_focus(buttons)
	visibility_changed.connect(_focus_resume)
	hide()


func _focus_resume() -> void:
	if visible and is_instance_valid(resume_button):
		resume_button.grab_focus()
