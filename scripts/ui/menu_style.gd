class_name MenuStyle
extends RefCounted

const FONT = preload("res://assets/fonts/oswald/Oswald.ttf")
const SURFACE = preload("res://assets/art/menu/dialog_surface.png")

const PAPER := Color("#e4e2d8")
const MUTED := Color("#a2b0ae")
const TEAL := Color("#8eb8b2")
const COPPER := Color("#c77549")
const LINE := Color("#405451")


static func panel(minimum_width: float) -> PanelContainer:
	var container := PanelContainer.new()
	var surface := StyleBoxTexture.new()
	surface.texture = SURFACE
	surface.set_texture_margin_all(10.0)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		surface.set_content_margin(side, 30.0)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		surface.set_content_margin(side, 24.0)
	container.add_theme_stylebox_override("panel", surface)
	container.custom_minimum_size.x = minimum_width
	return container


static func label(value: String, font_size: int, color: Color = PAPER, condensed: bool = false) -> Label:
	var item := UiStyle.label(value, font_size, color)
	if condensed:
		item.add_theme_font_override("font", FONT)
	return item


static func heading(value: String, shortcut: String = "", title_size: int = 36) -> HBoxContainer:
	var header := UiStyle.hbox(16)
	var title := label(value, title_size, PAPER, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if not shortcut.is_empty():
		var hint := label(shortcut, 16, MUTED, true)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(hint)
	return header


static func rule(color: Color = LINE, vertical: bool = false) -> ColorRect:
	var item := ColorRect.new()
	item.color = color
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.custom_minimum_size = Vector2(1.0, 0.0) if vertical else Vector2(0.0, 1.0)
	return item


static func _box(fill: Color, outline: Color, radius: int = 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = outline
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box


static func _apply_font(button: Button, font_size: int) -> void:
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_focus_color", PAPER)
	button.add_theme_color_override("font_pressed_color", Color("#f1d6b6"))
	button.add_theme_color_override("font_disabled_color", Color("#737e7c"))
	button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), COPPER))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func button(value: String, accent: bool = false) -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size.y = 50
	_apply_font(item, 22)
	var normal := Color("#713b2c") if accent else Color("#182728")
	var hover := Color("#8e4b34") if accent else Color("#263d3c")
	var pressed := Color("#542b21") if accent else Color("#101b1d")
	var outline := Color("#a46143") if accent else LINE
	item.add_theme_stylebox_override("normal", _box(normal, outline))
	item.add_theme_stylebox_override("hover", _box(hover, COPPER if accent else TEAL))
	item.add_theme_stylebox_override("pressed", _box(pressed, COPPER))
	item.add_theme_stylebox_override("disabled", _box(Color("#121a1c"), Color("#303b3d")))
	return item


static func link_focus(buttons: Array[Button]) -> void:
	for i in buttons.size():
		var button := buttons[i]
		var previous := buttons[(i + buttons.size() - 1) % buttons.size()]
		var next := buttons[(i + 1) % buttons.size()]
		button.focus_neighbor_top = button.get_path_to(previous)
		button.focus_neighbor_bottom = button.get_path_to(next)
		button.focus_previous = button.get_path_to(previous)
		button.focus_next = button.get_path_to(next)
