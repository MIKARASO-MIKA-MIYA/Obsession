extends PanelContainer

signal minimize_requested
signal close_requested

const Style = preload("res://scripts/artist/computer_style.gd")

var content: VBoxContainer
var title: Label
var title_bar: PanelContainer
var maximize_button: Button
var maximized := false
var _restore_rect := Rect2()
var _dragging := false
var _drag_offset := Vector2.ZERO


func setup(caption: String, icon_id: String, dimensions: Vector2) -> void:
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	var frame := Style.box(Style.SURFACE, Color("8fa5bf"), 9, 0)
	frame.shadow_color = Color(0.01, 0.04, 0.10, 0.48)
	frame.shadow_size = 12
	frame.shadow_offset = Vector2(2, 5)
	add_theme_stylebox_override("panel", frame)
	var shell := UiStyle.vbox(0)
	add_child(shell)
	title_bar = Style.panel(Color("dce8f5"), Color("cad9e8"), 7, 5)
	title_bar.mouse_filter = MOUSE_FILTER_STOP
	shell.add_child(title_bar)
	var row := UiStyle.hbox(7)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	title_bar.add_child(row)
	var icon := TextureRect.new()
	icon.texture = Style.icon(icon_id)
	icon.modulate = Color("41678d")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(25, 25)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(icon)
	title = Style.label(caption, 15)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(title)
	title_bar.gui_input.connect(_title_input)
	var minimize := _window_button(row, "MinimizeWindow", "−", StoryContent.text("Свернуть"))
	minimize.pressed.connect(func(): minimize_requested.emit())
	maximize_button = _window_button(row, "MaximizeWindow", "□", StoryContent.text("Развернуть"))
	maximize_button.pressed.connect(toggle_maximized)
	var close := _window_button(row, "CloseWindow", "×", StoryContent.text("Закрыть окно"))
	close.pressed.connect(func(): close_requested.emit())
	content = UiStyle.vbox(0)
	content.size_flags_vertical = SIZE_EXPAND_FILL
	shell.add_child(content)
	size = dimensions


func _window_button(parent: Control, node_name: String, text: String, hint: String) -> Button:
	var button := Style.button(text)
	button.name = node_name
	button.custom_minimum_size = Vector2(38, 29)
	button.tooltip_text = hint
	button.focus_mode = FOCUS_NONE
	parent.add_child(button)
	return button


func set_caption(caption: String) -> void:
	title.text = caption


func _title_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.double_click:
			toggle_maximized()
		elif event.pressed and not maximized:
			_dragging = true
			_drag_offset = title_bar.get_global_transform() * event.position - global_position
		else:
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			global_position = title_bar.get_global_transform() * event.position - _drag_offset
			fit_bounds()
		else:
			_dragging = false


func toggle_maximized() -> void:
	_dragging = false
	if maximized:
		maximized = false
		position = _restore_rect.position
		size = _restore_rect.size
	else:
		_restore_rect = Rect2(position, size)
		maximized = true
	fit_bounds()
	maximize_button.text = "▣" if maximized else "□"
	maximize_button.tooltip_text = StoryContent.text("Восстановить окно") if maximized else StoryContent.text("Развернуть")


func fit_bounds() -> void:
	var area: Vector2 = get_parent().size
	if maximized:
		position = Vector2.ZERO
		size = area
	else:
		size = size.min(area)
		position = position.clamp(Vector2.ZERO, (area - size).max(Vector2.ZERO))
