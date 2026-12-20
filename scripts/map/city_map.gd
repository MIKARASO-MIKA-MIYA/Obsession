extends Control

const MAP_SIZE := Vector2(740, 395)

signal close_requested
signal travel_requested(id: String, scene: String)
var points: Array
var map_area: Control
var map_status: Label


func _ready() -> void:
	UiStyle.full_rect(self)
	points = StoryContent.read_dictionary("res://data/city_map.json").get("locations", [])
	var dimmer := UiStyle.screen_dimmer(0.34)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.quiet_panel(0.91)
	center.add_child(panel)
	var content := UiStyle.vbox(8)
	panel.add_child(UiStyle.margin(content, 10))
	var header := UiStyle.hbox(12)
	content.add_child(header)
	var title := MenuStyle.label(StoryContent.text("Карта города"), 27, MenuStyle.PAPER, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UiStyle.quiet_button(StoryContent.text("Закрыть  M"), 14)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): close_requested.emit())
	header.add_child(close)
	map_area = Control.new()
	map_area.custom_minimum_size = MAP_SIZE
	map_area.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(map_area)
	map_status = UiStyle.label(StoryContent.text("Доступные места открываются по мере сюжета."), 14, UiStyle.MUTED)
	content.add_child(map_status)
	hide()


func open_map() -> void:
	for child in map_area.get_children():
		map_area.remove_child(child)
		child.queue_free()
	var image := TextureRect.new()
	image.texture = preload("res://assets/art/map.svg")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_area.add_child(image)
	UiStyle.full_rect(image)
	for point in points:
		var id := str(point.id)
		var available := GameState.location_available(id, bool(point.get("available", false)))
		var current := id == GameState.location
		var suffix := StoryContent.text(" · Вы здесь") if current else (StoryContent.text(" · Доступно") if available else StoryContent.text(" · Закрыто"))
		var button := UiStyle.quiet_button(str(point.name) + suffix, 14)
		button.name = "Location_" + id
		button.disabled = not available
		var plate := button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		plate.bg_color = Color(0.09, 0.11, 0.10, 0.9)
		plate.border_color = Color(0.81, 0.73, 0.59, 0.48 if current else 0.22)
		button.add_theme_stylebox_override("normal", plate)
		button.add_theme_stylebox_override("disabled", plate)
		var hover_plate := plate.duplicate() as StyleBoxFlat
		hover_plate.bg_color = Color(0.19, 0.21, 0.18, 0.96)
		button.add_theme_stylebox_override("hover", hover_plate)
		button.add_theme_stylebox_override("pressed", hover_plate)
		button.add_theme_color_override("font_disabled_color", UiStyle.MUTED)
		if current:
			button.add_theme_color_override("font_color", UiStyle.AMBER)
		button.pressed.connect(_select.bind(point))
		map_area.add_child(button)
		button.size = button.get_combined_minimum_size()
		var coordinates := Vector2(float(point.position[0]), float(point.position[1]))
		button.position = coordinates * MAP_SIZE - button.size * 0.5
	map_status.text = StoryContent.text("Доступные места открываются по мере сюжета.")
	show()


func _select(point: Dictionary) -> void:
	if str(point.id) == GameState.location:
		close_requested.emit()
		return
	var path := str(point.get("scene", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		map_status.text = StoryContent.text("Локация будет добавлена в следующей версии.")
		return
	travel_requested.emit(str(point.id), path)
