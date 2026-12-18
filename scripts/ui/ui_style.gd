class_name UiStyle
extends RefCounted

const INK := Color("#202326")
const PANEL := Color("#20282c")
const PAPER := Color("#e8e3d9")
const MUTED := Color("#aeb4b3")
const TEAL := Color("#b2c8bf")
const AMBER := Color("#dcb886")
const LINE := Color("#485354")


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
