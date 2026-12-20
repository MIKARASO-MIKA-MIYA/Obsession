extends RefCounted

const INK := Color("203248")
const MUTED := Color("64748b")
const BLUE := Color("285e9d")
const SURFACE := Color("f3f6fa")
const PAPER := Color("ffffff")
const LINE := Color("d9e2ed")
const DARK := Color("142b47")
const LIGHT := Color("eaf3ff")

const ICONS := {
	"start": [[4,4,11,4,11,11,4,11,4,4], [14,4,21,4,21,11,14,11,14,4], [4,14,11,14,11,21,4,21,4,14], [14,14,21,14,21,21,14,21,14,14]],
	"files": [[3,7,10,7,12,10,22,10,22,20,3,20,3,7], [3,7,3,4,11,4,13,7,20,7,20,10]],
	"browser": [[12,2,19,5,22,12,19,19,12,22,5,19,2,12,5,5,12,2], [2,12,22,12], [12,2,8,8,8,16,12,22,16,16,16,8,12,2]],
	"computer": [[3,4,21,4,21,17,3,17,3,4], [12,17,12,21], [7,21,17,21], [6,7,18,7]],
	"trash": [[5,7,19,7,17,22,7,22,5,7], [3,7,21,7], [8,7,8,3,16,3,16,7], [10,10,10,18], [14,10,14,18]],
	"settings": [[4,4,20,4], [4,12,20,12], [4,20,20,20], [9,2,9,6], [15,10,15,14], [9,18,9,22]],
	"art": [[3,3,21,3,21,21,3,21,3,3], [4,18,9,11,13,15,16,10,21,17], [15,7,17,7]],
	"docs": [[6,2,15,2,20,7,20,22,6,22,6,2], [15,2,15,7,20,7], [9,12,17,12], [9,16,17,16]],
	"sound": [[3,9,7,9,12,4,12,20,7,15,3,15,3,9], [15,8,18,12,15,16], [19,5,23,12,19,19]],
	"network": [[3,8,8,4,16,4,21,8], [6,12,10,9,14,9,18,12], [9,16,12,13,15,16], [12,19,12,20]],
	"site": [[4,21,12,3,20,21], [7,15,17,15], [3,21,21,21]]
}

const ICON_COLORS := {
	"browser": "73c8f0", "files": "f1c979", "computer": "96c0ff", "trash": "d3e6ed",
	"settings": "a9c8df", "art": "e9ac93", "docs": "accaf1", "site": "a5d0ef"
}

static var _icons: Dictionary = {}


static func icon(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var color := Color(ICON_COLORS.get(id, "eaf3ff"))
	for line in ICONS[id]:
		for index in range(0, line.size() - 2, 2):
			var start := Vector2(line[index], line[index + 1]) * 2.4 + Vector2(3, 3)
			var end := Vector2(line[index + 2], line[index + 3]) * 2.4 + Vector2(3, 3)
			for pixel in range(ceili(start.distance_to(end)) + 1):
				var dot := Vector2i(start.move_toward(end, pixel).round())
				image.fill_rect(Rect2i(dot - Vector2i.ONE, Vector2i(3, 3)), color)
	var texture := ImageTexture.create_from_image(image)
	_icons[id] = texture
	return texture


static func box(fill: Color, border: Color = LINE, radius: int = 6, margin: int = 10) -> StyleBoxFlat:
	var result := UiStyle.style_box(fill, border, radius)
	for side in ["left", "right", "top", "bottom"]:
		result.set("content_margin_" + side, float(margin))
	return result


static func panel(fill: Color = PAPER, border: Color = LINE, radius: int = 8, margin: int = 12) -> PanelContainer:
	var item := PanelContainer.new()
	item.add_theme_stylebox_override("panel", box(fill, border, radius, margin))
	return item


static func label(value: String, font_size: int = 16, color: Color = INK, wrap: bool = false) -> Label:
	var item := UiStyle.label(value, font_size, color)
	if wrap:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


static func button(title: String, accent: bool = false, dark: bool = false) -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 34
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size", 15)
	var text_color := LIGHT if dark or accent else INK
	var base := Color("263e5a") if dark else BLUE if accent else PAPER
	var hover := Color("355575") if dark else Color("3476b8") if accent else Color("e6effa")
	var border := Color("50708e") if dark else BLUE if accent else LINE
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(state, text_color)
	item.add_theme_color_override("font_disabled_color", Color("8798ad"))
	item.add_theme_stylebox_override("normal", box(base, border, 5, 7))
	item.add_theme_stylebox_override("hover", box(hover, border, 5, 7))
	item.add_theme_stylebox_override("pressed", box(hover.darkened(0.1), BLUE if not dark else LIGHT, 5, 7))
	item.add_theme_stylebox_override("hover_pressed", item.get_theme_stylebox("pressed"))
	item.add_theme_stylebox_override("disabled", box(base.darkened(0.06), border, 5, 7))
	item.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, Color("75aee9"), 5, 7))
	return item


static func input_field(hint: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.custom_minimum_size.y = 36
	field.add_theme_font_size_override("font_size", 15)
	field.add_theme_color_override("font_color", INK)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	field.add_theme_color_override("caret_color", BLUE)
	field.add_theme_stylebox_override("normal", box(Color("edf2f8"), LINE, 6, 8))
	field.add_theme_stylebox_override("focus", box(PAPER, Color("6a9bcd"), 6, 8))
	return field


static func picture(id: String, height: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = preload("res://scripts/artist/catalog.gd").ARTWORK[id]
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size.y = height
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


static func scroll(column: Control) -> ScrollContainer:
	var view := ScrollContainer.new()
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.add_child(column)
	return view


static func clock_text() -> String:
	var minutes := int(GameState.apartment_minutes)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]
