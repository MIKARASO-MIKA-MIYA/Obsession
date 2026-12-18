extends Control

signal resume_requested
signal settings_requested
signal menu_requested

func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer()
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	panel.custom_minimum_size.x = 390
	center.add_child(panel)
	var content := UiStyle.vbox(12)
	panel.add_child(UiStyle.margin(content))
	content.add_child(UiStyle.label("Пауза", 32))
	var resume := UiStyle.button("Продолжить  [Esc]", true)
	resume.pressed.connect(func(): resume_requested.emit())
	content.add_child(resume)
	var settings := UiStyle.button("Настройки")
	settings.pressed.connect(func(): settings_requested.emit())
	content.add_child(settings)
	var menu := UiStyle.button("Сохранить и выйти в меню")
	menu.pressed.connect(func(): menu_requested.emit())
	content.add_child(menu)
	hide()
