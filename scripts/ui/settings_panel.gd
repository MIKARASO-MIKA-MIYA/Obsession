extends Control

signal close_requested

var fullscreen: CheckButton
var reduced_motion: CheckButton
var back_button: Button
var dialogue_speed: OptionButton
var volume: HSlider
var music: HSlider
var effects: HSlider
var controls_hint: CheckButton
var language: OptionButton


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
	content.add_child(MenuStyle.heading(StoryContent.text("Настройки"), "Esc", 27))
	content.add_child(MenuStyle.rule())

	var columns := UiStyle.hbox(17)
	content.add_child(columns)
	var left := UiStyle.vbox(7)
	left.custom_minimum_size.x = 270
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(MenuStyle.label(StoryContent.text("Экран"), 16, MenuStyle.MUTED, true))
	fullscreen = UiStyle.quiet_switch(StoryContent.text("Полноэкранный режим"), GameState.settings.fullscreen)
	fullscreen.name = "Fullscreen"
	fullscreen.toggled.connect(func(value: bool): GameState.update_setting("fullscreen", value))
	left.add_child(fullscreen)
	left.add_child(MenuStyle.label(StoryContent.text("Доступность"), 16, MenuStyle.MUTED, true))
	reduced_motion = UiStyle.quiet_switch(StoryContent.text("Уменьшить анимацию"), GameState.settings.reduced_motion)
	reduced_motion.name = "ReducedMotion"
	reduced_motion.toggled.connect(func(value: bool): GameState.update_setting("reduced_motion", value))
	left.add_child(reduced_motion)
	var description := UiStyle.wrapped_label(StoryContent.text("Отключает плавные переходы и анимацию интерфейса."), 13, MenuStyle.MUTED)
	left.add_child(description)
	left.add_child(UiStyle.label(StoryContent.text("Скорость реплик"), 16, UiStyle.MUTED))
	dialogue_speed = OptionButton.new()
	dialogue_speed.add_item(StoryContent.text("Мгновенно"), 0)
	dialogue_speed.add_item(StoryContent.text("Неспешно"), 24)
	dialogue_speed.add_item(StoryContent.text("Обычно"), 40)
	dialogue_speed.add_item(StoryContent.text("Быстро"), 72)
	dialogue_speed.item_selected.connect(func(index: int):
		GameState.update_setting("dialogue_speed", dialogue_speed.get_item_id(index)))
	left.add_child(dialogue_speed)
	controls_hint = UiStyle.quiet_switch(StoryContent.text("Подсказки управления"), GameState.settings.show_controls)
	controls_hint.toggled.connect(func(value: bool): GameState.update_setting("show_controls", value))
	left.add_child(controls_hint)
	left.add_child(UiStyle.label(StoryContent.text("Язык"), 16, UiStyle.MUTED))
	language = OptionButton.new()
	language.name = "Language"
	language.add_item("Русский")
	language.add_item("English")
	language.item_selected.connect(_change_language)
	left.add_child(language)
	volume = _volume_slider(left, StoryContent.text("Общая громкость"), "volume")
	music = _volume_slider(left, StoryContent.text("Музыка"), "music_volume")
	effects = _volume_slider(left, StoryContent.text("Звуки и окружение"), "effects_volume")

	columns.add_child(MenuStyle.rule(MenuStyle.LINE, true))
	var right := UiStyle.vbox(5)
	right.custom_minimum_size.x = 177
	columns.add_child(right)
	right.add_child(MenuStyle.label(StoryContent.text("Управление"), 16, MenuStyle.MUTED, true))
	for entry in [["A / D  ← →", StoryContent.text("Движение")], ["E", StoryContent.text("Взаимодействие")], ["Q", StoryContent.text("Задания")], ["P", StoryContent.text("Телефон")], ["M", StoryContent.text("Карта")], ["Esc", StoryContent.text("Пауза / назад")]]:
		right.add_child(UiStyle.key_hint(entry[0], entry[1], 83))

	content.add_child(MenuStyle.rule())
	var footer := UiStyle.hbox(14)
	content.add_child(footer)
	var note := MenuStyle.label(StoryContent.text("Сохраняется автоматически"), 13, MenuStyle.MUTED)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(note)
	back_button = UiStyle.quiet_button(StoryContent.text("Назад"))
	back_button.name = "BackButton"
	back_button.custom_minimum_size.x = 64
	back_button.pressed.connect(func(): close_requested.emit())
	footer.add_child(back_button)

	var controls: Array[Control] = [fullscreen, reduced_motion, dialogue_speed, controls_hint, language, volume, music, effects, back_button]
	for index in controls.size():
		var control := controls[index]
		var previous := controls[posmod(index - 1, controls.size())]
		var next := controls[(index + 1) % controls.size()]
		control.focus_previous = control.get_path_to(previous)
		control.focus_next = control.get_path_to(next)
		control.focus_neighbor_top = control.focus_previous
		control.focus_neighbor_bottom = control.focus_next
	visibility_changed.connect(_sync_settings)
	hide()


func _sync_settings() -> void:
	if not visible or not is_instance_valid(fullscreen):
		return
	fullscreen.set_pressed_no_signal(GameState.settings.fullscreen)
	reduced_motion.set_pressed_no_signal(GameState.settings.reduced_motion)
	dialogue_speed.select(maxi(0, dialogue_speed.get_item_index(GameState.settings.dialogue_speed)))
	controls_hint.set_pressed_no_signal(GameState.settings.show_controls)
	language.select(1 if GameState.settings.language == "en" else 0)
	volume.set_value_no_signal(GameState.settings.volume)
	music.set_value_no_signal(GameState.settings.music_volume)
	effects.set_value_no_signal(GameState.settings.effects_volume)
	fullscreen.grab_focus()


func _change_language(index: int) -> void:
	var locale := "en" if index == 1 else "ru"
	if locale == GameState.settings.language:
		return
	GameState.update_setting("language", locale)
	get_tree().reload_current_scene.call_deferred()


func _volume_slider(column: VBoxContainer, title: String, key: String) -> HSlider:
	column.add_child(UiStyle.label(title, 16, UiStyle.MUTED))
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value_changed.connect(func(value: float): GameState.update_setting(key, value))
	column.add_child(slider)
	return slider
