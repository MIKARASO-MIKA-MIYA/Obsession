extends Control

signal confirmed
signal canceled

var cancel_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.72)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := MenuStyle.panel(500)
	center.add_child(panel)
	var content := UiStyle.vbox(18)
	panel.add_child(content)
	content.add_child(MenuStyle.heading(StoryContent.text("НОВАЯ ИГРА")))
	content.add_child(MenuStyle.rule())
	content.add_child(UiStyle.wrapped_label(StoryContent.text("Начать заново? Текущее сохранение будет заменено."), 20, MenuStyle.PAPER))
	var actions := UiStyle.hbox(12)
	content.add_child(actions)
	cancel_button = MenuStyle.button(StoryContent.text("Отмена"))
	cancel_button.name = "CancelButton"
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_button.pressed.connect(func(): canceled.emit())
	actions.add_child(cancel_button)
	var confirm_button := MenuStyle.button(StoryContent.text("Начать заново"), true)
	confirm_button.name = "ConfirmButton"
	confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_button.pressed.connect(func(): confirmed.emit())
	actions.add_child(confirm_button)
	cancel_button.focus_neighbor_right = cancel_button.get_path_to(confirm_button)
	confirm_button.focus_neighbor_left = confirm_button.get_path_to(cancel_button)
	var controls: Array[Button] = [cancel_button, confirm_button]
	MenuStyle.link_focus(controls)
	hide()


func open() -> void:
	show()
	cancel_button.grab_focus()
