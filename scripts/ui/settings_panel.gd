extends Control

signal close_requested

var fullscreen: CheckButton
var reduced_motion: CheckButton
var back_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.34)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.quiet_panel(0.91)
	panel.custom_minimum_size.x = 550
	center.add_child(panel)
	var content := UiStyle.vbox(11)
	panel.add_child(UiStyle.margin(content, 10))
	content.add_child(MenuStyle.heading("Настройки", "Esc", 27))
	content.add_child(MenuStyle.rule())

	var columns := UiStyle.hbox(17)
	content.add_child(columns)
	var left := UiStyle.vbox(7)
	left.custom_minimum_size.x = 270
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(MenuStyle.label("Экран", 16, MenuStyle.MUTED, true))
	fullscreen = UiStyle.quiet_switch("Полноэкранный режим", GameState.settings.fullscreen)
	fullscreen.name = "Fullscreen"
	fullscreen.toggled.connect(func(value: bool): GameState.update_setting("fullscreen", value))
	left.add_child(fullscreen)
	left.add_child(MenuStyle.label("Доступность", 16, MenuStyle.MUTED, true))
	reduced_motion = UiStyle.quiet_switch("Уменьшить анимацию", GameState.settings.reduced_motion)
	reduced_motion.name = "ReducedMotion"
	reduced_motion.toggled.connect(func(value: bool): GameState.update_setting("reduced_motion", value))
	left.add_child(reduced_motion)
	var description := UiStyle.wrapped_label("Отключает плавные переходы и анимацию интерфейса.", 13, MenuStyle.MUTED)
	left.add_child(description)

	columns.add_child(MenuStyle.rule(MenuStyle.LINE, true))
	var right := UiStyle.vbox(5)
	right.custom_minimum_size.x = 177
	columns.add_child(right)
	right.add_child(MenuStyle.label("Управление", 16, MenuStyle.MUTED, true))
	for entry in [["A / D", "Движение"], ["E", "Взаимодействие"], ["Q", "Задания"], ["P", "Телефон"], ["M", "Карта"], ["Esc", "Пауза / назад"]]:
		right.add_child(UiStyle.key_hint(entry[0], entry[1], 42))

	content.add_child(MenuStyle.rule())
	var footer := UiStyle.hbox(14)
	content.add_child(footer)
	var note := MenuStyle.label("Сохраняется автоматически", 13, MenuStyle.MUTED)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(note)
	back_button = UiStyle.quiet_button("Назад")
	back_button.name = "BackButton"
	back_button.custom_minimum_size.x = 64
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
