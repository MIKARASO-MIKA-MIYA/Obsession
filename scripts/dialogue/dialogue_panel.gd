extends Control

signal finished

const HERO_PORTRAIT := preload("res://assets/art/player/hero_portrait.png")

var conversations: Dictionary
var nodes: Dictionary
var current: Dictionary
var speaker: Label
var portrait: TextureRect
var line_label: Label
var actions: VBoxContainer
var advance_button: Button
var active := false


func _ready() -> void:
	UiStyle.full_rect(self)
	conversations = StoryContent.read_dictionary("res://data/dialogues.json").get("conversations", {})
	var dimmer := UiStyle.screen_dimmer(0.22)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var panel := UiStyle.panel()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 145
	panel.offset_right = -145
	panel.offset_top = -280
	panel.offset_bottom = -30
	var row := UiStyle.hbox(20)
	panel.add_child(UiStyle.margin(row, 8))
	portrait = TextureRect.new()
	portrait.name = "HeroPortrait"
	portrait.texture = HERO_PORTRAIT
	portrait.custom_minimum_size = Vector2(176, 0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var content := UiStyle.vbox(8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(content)
	speaker = UiStyle.label("", 18, UiStyle.TEAL)
	content.add_child(speaker)
	line_label = UiStyle.wrapped_label("", 24)
	content.add_child(line_label)
	actions = UiStyle.vbox(6)
	content.add_child(actions)
	hide()


func start_dialogue(id: String) -> bool:
	if not conversations.has(id):
		return false
	var conversation: Dictionary = conversations[id]
	nodes = conversation.get("nodes", {})
	active = true
	show()
	_show_node(str(conversation.get("start", "")))
	return active


func _show_node(id: String) -> void:
	var visited: Array[String] = []
	while not id.is_empty() and nodes.has(id) and id not in visited:
		visited.append(id)
		var candidate: Dictionary = nodes[id]
		if GameState.conditions_met(candidate.get("conditions", {})):
			current = candidate
			_render()
			return
		id = str(candidate.get("fallback", ""))
	close_dialogue()


func _render() -> void:
	GameState.apply_events(current.get("events", []))
	speaker.text = str(current.get("speaker", ""))
	portrait.visible = speaker.text == "Герой"
	if current.get("kind", "speech") == "thought":
		speaker.text += "  ·  Мысли"
		speaker.add_theme_color_override("font_color", UiStyle.AMBER)
	else:
		speaker.add_theme_color_override("font_color", UiStyle.TEAL)
	line_label.text = str(current.get("text", ""))
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	advance_button = null
	for choice in current.get("choices", []):
		if not GameState.conditions_met(choice.get("conditions", {})):
			continue
		var button := UiStyle.button(str(choice.get("text", "")))
		button.pressed.connect(_choose.bind(choice))
		actions.add_child(button)
	if actions.get_child_count() == 0:
		var has_next := not str(current.get("next", "")).is_empty()
		advance_button = UiStyle.button("Далее  [E]" if has_next else "Закрыть  [E]", true)
		advance_button.pressed.connect(advance)
		actions.add_child(advance_button)


func _choose(choice: Dictionary) -> void:
	if not active:
		return
	GameState.apply_events(choice.get("events", []))
	_show_node(str(choice.get("next", "")))


func advance() -> void:
	if active and is_instance_valid(advance_button):
		_show_node(str(current.get("next", "")))


func close_dialogue() -> void:
	if not active:
		return
	active = false
	hide()
	finished.emit()
