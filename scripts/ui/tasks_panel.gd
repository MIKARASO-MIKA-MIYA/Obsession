extends Control

signal close_requested

var summary: Label
var fridge_task: Label
var rent_task: Label
var exit_task: Label
var close_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.34)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.quiet_panel(0.91)
	panel.custom_minimum_size.x = 410
	center.add_child(panel)
	var content := UiStyle.vbox(9)
	panel.add_child(UiStyle.margin(content, 10))
	content.add_child(MenuStyle.heading("Задания", "Q / Esc", 27))
	content.add_child(MenuStyle.rule())
	summary = MenuStyle.label("", 19, MenuStyle.PAPER, true)
	content.add_child(summary)
	fridge_task = MenuStyle.label("", 16)
	content.add_child(fridge_task)
	rent_task = MenuStyle.label("", 16)
	content.add_child(rent_task)
	exit_task = UiStyle.wrapped_label("", 16, UiStyle.AMBER)
	content.add_child(exit_task)
	close_button = UiStyle.quiet_button("Закрыть", 16)
	close_button.pressed.connect(func(): close_requested.emit())
	content.add_child(close_button)
	hide()


func open_tasks() -> void:
	summary.text = "Осмотреть квартиру (%d/2)" % GameState.progress()
	_set_task(fridge_task, "Проверить холодильник на кухне", GameState.has_flag("refrigerator_checked"))
	_set_task(rent_task, "Прочитать уведомление в прихожей", GameState.has_flag("rent_notice_read"))
	var hint := GameState.active_artist_hint()
	if hint.is_empty():
		hint = "Кабинет · найти заказ в Obsidian Arts" if GameState.artist_orders.is_empty() else "Прихожая · завершить эпизод у двери"
	exit_task.text = hint
	show()
	close_button.grab_focus()


func _set_task(label: Label, text: String, done: bool) -> void:
	label.text = ("✓  " if done else "○  ") + text
	label.add_theme_color_override("font_color", MenuStyle.TEAL if done else MenuStyle.PAPER)
