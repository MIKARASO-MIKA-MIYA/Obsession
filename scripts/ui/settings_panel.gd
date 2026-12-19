extends Control

signal close_requested

var fullscreen: CheckButton
var reduced_motion: CheckButton
var back_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.66)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := MenuStyle.panel(780)
	center.add_child(panel)
	var content := UiStyle.vbox(19)
	panel.add_child(content)
	content.add_child(MenuStyle.heading("НАСТРОЙКИ", "ESC / НАЗАД"))
	content.add_child(MenuStyle.rule())

	var columns := UiStyle.hbox(26)
	content.add_child(columns)
	var left := UiStyle.vbox(12)
	left.custom_minimum_size.x = 380
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(MenuStyle.label("ЭКРАН", 17, MenuStyle.TEAL, true))
	fullscreen = MenuStyle.switch_button("Полноэкранный режим", GameState.settings.fullscreen)
	fullscreen.name = "Fullscreen"
	fullscreen.toggled.connect(func(value: bool): GameState.update_setting("fullscreen", value))
	left.add_child(fullscreen)
	left.add_child(MenuStyle.label("ДОСТУПНОСТЬ", 17, MenuStyle.TEAL, true))
	reduced_motion = MenuStyle.switch_button("Уменьшить анимацию", GameState.settings.reduced_motion)
	reduced_motion.name = "ReducedMotion"
	reduced_motion.toggled.connect(func(value: bool): GameState.update_setting("reduced_motion", value))
	left.add_child(reduced_motion)
	var description := UiStyle.wrapped_label("Отключает плавные переходы и анимацию интерфейса.", 15, MenuStyle.MUTED)
	left.add_child(description)

	columns.add_child(MenuStyle.rule(MenuStyle.LINE, true))
	var right := UiStyle.vbox(9)
	right.custom_minimum_size.x = 245
	columns.add_child(right)
	right.add_child(MenuStyle.label("УПРАВЛЕНИЕ", 17, MenuStyle.TEAL, true))
	for entry in [["A / D", "Движение"], ["E", "Взаимодействие"], ["P", "Телефон"], ["M", "Карта"], ["Esc", "Пауза / назад"]]:
		right.add_child(MenuStyle.key_row(entry[0], entry[1]))

	content.add_child(MenuStyle.rule())
	var footer := UiStyle.hbox(14)
	content.add_child(footer)
	var note := MenuStyle.label("Изменения сохраняются автоматически", 15, MenuStyle.MUTED)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(note)
	back_button = MenuStyle.button("Назад", true)
	back_button.name = "BackButton"
	back_button.custom_minimum_size.x = 164
	back_button.pressed.connect(func(): close_requested.emit())
	footer.add_child(back_button)

	var controls: Array[Button] = [fullscreen, reduced_motion, back_button]
	MenuStyle.link_focus(controls)
	visibility_changed.connect(_sync_settings)
	hide()


func _sync_settings() -> void:
	if not visible or not is_instance_valid(fullscreen):
		return
	fullscreen.set_pressed_no_signal(GameState.settings.fullscreen)
	reduced_motion.set_pressed_no_signal(GameState.settings.reduced_motion)
	fullscreen.grab_focus()
