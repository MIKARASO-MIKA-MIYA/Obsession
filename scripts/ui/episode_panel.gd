extends Control

signal menu_requested

func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.88)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	panel.custom_minimum_size.x = 490
	center.add_child(panel)
	var box := UiStyle.vbox(16)
	panel.add_child(UiStyle.margin(box))
	box.add_child(UiStyle.label("Эпизод завершён", 32))
	box.add_child(UiStyle.wrapped_label("Квартира осмотрена. Дальнейшая история появится в следующей версии.", 22))
	var menu := UiStyle.button("В главное меню", true)
	menu.name = "EpisodeMenuButton"
	menu.pressed.connect(func(): menu_requested.emit())
	box.add_child(menu)
	hide()
