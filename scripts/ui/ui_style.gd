class_name UiStyle
extends RefCounted

const INK := Color("#202326")
const PANEL := Color("#292D30")
const PAPER := Color("#F2E5D2")
const MUTED := Color("#B6B6AE")
const TEAL := Color("#b2c8bf")
const AMBER := Color("#D9AD65")
const SUCCESS := Color("#7DA58D")
const DANGER := Color("#A64C56")
const LINE := Color("#485354")
const SWITCH_ON := preload("res://assets/art/menu/switch_on.png")
const SWITCH_OFF := preload("res://assets/art/menu/switch_off.png")


static func style_box(color: Color, border_color: Color = LINE, radius: int = 8, width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border_color
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box


static func label(value: String, font_size: int = 20, color: Color = PAPER) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	return item


static func wrapped_label(value: String, font_size: int = 20, color: Color = PAPER) -> Label:
	var item := label(value, font_size, color)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


static func button(value: String, accent: bool = false) -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size = Vector2(0, 48)
	item.add_theme_font_size_override("font_size", 20)
	item.add_theme_color_override("font_color", INK if accent else PAPER)
	item.add_theme_color_override("font_hover_color", INK if accent else PAPER)
	item.add_theme_color_override("font_pressed_color", INK if accent else PAPER)
	item.add_theme_color_override("font_disabled_color", Color("#767e7d"))
	item.add_theme_stylebox_override("normal", style_box(TEAL if accent else Color("#303b3d"), TEAL if accent else LINE))
	item.add_theme_stylebox_override("hover", style_box(Color("#cadbd2") if accent else Color("#465557"), TEAL))
	item.add_theme_stylebox_override("pressed", style_box(Color("#99b2a7") if accent else Color("#263234"), TEAL))
	item.add_theme_stylebox_override("disabled", style_box(Color("#272d2e"), Color("#394142")))
	item.add_theme_stylebox_override("focus", style_box(Color(0, 0, 0, 0), AMBER, 8, 2))
	return item


static func panel() -> PanelContainer:
	var item := PanelContainer.new()
	item.add_theme_stylebox_override("panel", style_box(PANEL, LINE, 12))
	return item


static func scene_panel(opacity: float = 0.96) -> PanelContainer:
	var item := PanelContainer.new()
	var surface := style_box(Color(0.075, 0.102, 0.123, opacity), Color("526c6b"), 3)
	surface.border_color = Color("799490")
	surface.border_width_left = 3
	surface.shadow_color = Color(0.035, 0.045, 0.060, 0.43)
	surface.shadow_size = 8
	item.add_theme_stylebox_override("panel", surface)
	return item


static func quiet_panel(opacity: float = 0.66) -> PanelContainer:
	var item := PanelContainer.new()
	var surface := style_box(Color(0.10, 0.11, 0.10, opacity), Color(0.83, 0.81, 0.74, 0.18), 6)
	surface.content_margin_left = 9
	surface.content_margin_right = 9
	surface.content_margin_top = 5
	surface.content_margin_bottom = 5
	item.add_theme_stylebox_override("panel", surface)
	return item


static func quiet_button(value: String, font_size: int = 15) -> Button:
	var item := Button.new()
	_style_quiet_button(item, value, font_size)
	return item


static func quiet_switch(value: String, checked: bool) -> CheckButton:
	var item := CheckButton.new()
	_style_quiet_button(item, value, 15)
	item.button_pressed = checked
	item.add_theme_icon_override("checked", SWITCH_ON)
	item.add_theme_icon_override("unchecked", SWITCH_OFF)
	item.add_theme_icon_override("checked_disabled", SWITCH_ON)
	item.add_theme_icon_override("unchecked_disabled", SWITCH_OFF)
	item.add_theme_icon_override("checked_mirrored", SWITCH_ON)
	item.add_theme_icon_override("unchecked_mirrored", SWITCH_OFF)
	item.add_theme_color_override("button_checked_color", Color.WHITE)
	item.add_theme_color_override("button_unchecked_color", Color.WHITE)
	item.add_theme_stylebox_override("pressed", item.get_theme_stylebox("normal"))
	item.add_theme_stylebox_override("hover_pressed", item.get_theme_stylebox("hover"))
	return item


static func _style_quiet_button(item: Button, value: String, font_size: int) -> void:
	item.text = value
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.custom_minimum_size.y = 30
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(state, PAPER)
	item.add_theme_stylebox_override("normal", _quiet_button_box(Color.TRANSPARENT, Color.TRANSPARENT))
	item.add_theme_stylebox_override("hover", _quiet_button_box(Color(0.88, 0.84, 0.74, 0.10), Color.TRANSPARENT))
	item.add_theme_stylebox_override("pressed", _quiet_button_box(Color(0.88, 0.84, 0.74, 0.17), Color.TRANSPARENT))
	item.add_theme_stylebox_override("focus", _quiet_button_box(Color.TRANSPARENT, Color(0.81, 0.73, 0.59, 0.62)))


static func _quiet_button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := style_box(fill, border, 4)
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


static func key_hint(keys: String, action: String, key_width: int = 23) -> HBoxContainer:
	var row := hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(key_width, 22)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", _quiet_button_box(Color(0.10, 0.11, 0.10, 0.25), Color(0.86, 0.83, 0.75, 0.24)))
	var key_label := label(keys, 13, PAPER)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(key_label)
	row.add_child(chip)
	var action_label := label(action, 14, PAPER)
	action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(action_label)
	return row


static func margin(child: Control, amount: int = 20) -> MarginContainer:
	var result := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		result.add_theme_constant_override("margin_" + side, amount)
	result.add_child(child)
	return result


static func vbox(spacing: int = 12) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", spacing)
	return result


static func hbox(spacing: int = 12) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", spacing)
	return result


static func full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func screen_dimmer(opacity: float = 0.58) -> ColorRect:
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.035, 0.044, 0.048, opacity)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	return dimmer
