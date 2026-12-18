extends Control

signal close_requested
signal travel_requested(id: String, scene: String)
var points: Array
var map_area: Control
var map_status: Label


func _ready() -> void:
	UiStyle.full_rect(self)
	points = StoryContent.read_dictionary("res://data/city_map.json").get("locations", [])
	var dimmer := UiStyle.screen_dimmer()
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	center.add_child(panel)
	var content := UiStyle.vbox(10)
	panel.add_child(content)
	var header := UiStyle.hbox()
	content.add_child(header)
	var title := UiStyle.label("Карта города", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UiStyle.button("Закрыть  [M]")
	close.pressed.connect(func(): close_requested.emit())
	header.add_child(close)
	map_area = Control.new()
	map_area.custom_minimum_size = Vector2(880, 470)
	content.add_child(map_area)
	map_status = UiStyle.label("Доступные места открываются по мере сюжета.", 18, UiStyle.MUTED)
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
	image.size = Vector2(880, 470)
	map_area.add_child(image)
	for point in points:
		var id := str(point.id)
		var available := GameState.location_available(id, bool(point.get("available", false)))
		var current := id == GameState.location
		var suffix := " · Вы здесь" if current else (" · Доступно" if available else " · Закрыто")
		var button := UiStyle.button(str(point.name) + suffix, current)
		button.name = "Location_" + id
		button.disabled = not available
		button.position = Vector2(float(point.position[0]) * 880 - 100, float(point.position[1]) * 470 - 24)
		button.pressed.connect(_select.bind(point))
		map_area.add_child(button)
	map_status.text = "Доступные места открываются по мере сюжета."
	show()


func _select(point: Dictionary) -> void:
	if str(point.id) == GameState.location:
		close_requested.emit()
		return
	var path := str(point.get("scene", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		map_status.text = "Локация будет добавлена в следующей версии."
		return
	travel_requested.emit(str(point.id), path)
