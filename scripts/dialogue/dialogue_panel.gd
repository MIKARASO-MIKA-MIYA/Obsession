extends Control

signal finished

const HERO_PORTRAIT := preload("res://assets/art/player/hero_portrait.png")
const REDESIGN_PORTRAIT := "res://assets/art/redesign/hero_portrait.png"
const HISTORY_LIMIT := 60
const BOTTOM_MARGIN := 114.0
const PANEL_WIDTH := 434.0

var conversations: Dictionary
var nodes: Dictionary
var current: Dictionary
var speaker: Label
var _mode_title: Label
var portrait: TextureRect
var line_label: Label
var actions: VBoxContainer
var advance_button: Button
var active := false
var _sheet: PanelContainer
var _log: ScrollContainer
var _log_entries: VBoxContainer
var _transcript: Array[Dictionary] = []
var _history_button: Button
var _tween: Tween
var _history_open := true
var _reveal_progress := 0.0


func _ready() -> void:
	UiStyle.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	conversations = StoryContent.read_dictionary("res://data/dialogues.json").get("conversations", {})
	_sheet = UiStyle.scene_panel()
	_sheet.custom_minimum_size.x = PANEL_WIDTH
	_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_sheet.offset_bottom = -BOTTOM_MARGIN

	var content := UiStyle.vbox(11)
	_sheet.add_child(content)
	var history_row := UiStyle.hbox(8)
	content.add_child(history_row)
	_mode_title = MenuStyle.label("", 24, UiStyle.PAPER, true)
	_mode_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_row.add_child(_mode_title)
	_history_button = UiStyle.quiet_button(StoryContent.text("История"), 15)
	_history_button.name = "DialogueHistory"
	_history_button.pressed.connect(_toggle_history)
	history_row.add_child(_history_button)
	_log = ScrollContainer.new()
	_log.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log.custom_minimum_size.y = 144
	content.add_child(_log)
	_log_entries = UiStyle.vbox(5)
	_log_entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.add_child(_log_entries)
	_log.hide()
	content.add_child(MenuStyle.rule())
	speaker = MenuStyle.label("", 21, UiStyle.AMBER, true)
	content.add_child(speaker)
	line_label = UiStyle.wrapped_label("", 21)
	line_label.custom_minimum_size.y = 38
	content.add_child(line_label)
	# Wrapped text can shrink after the container assigns the label its real width.
	line_label.minimum_size_changed.connect(_sheet.reset_size, CONNECT_DEFERRED)
	actions = UiStyle.vbox(4)
	content.add_child(actions)
	portrait = TextureRect.new()
	portrait.name = "HeroPortrait"
	portrait.texture = load(REDESIGN_PORTRAIT) as Texture2D if ResourceLoader.exists(REDESIGN_PORTRAIT) else HERO_PORTRAIT
	portrait.custom_minimum_size = Vector2(174, 146)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(portrait)
	hide()


func start_dialogue(id: String, actor_screen_x: float = 0.0) -> bool:
	if not conversations.has(id):
		return false
	var conversation: Dictionary = conversations[id]
	nodes = conversation.get("nodes", {})
	active = true
	var right := actor_screen_x < size.x * 0.52
	var anchor := 1.0 if right else 0.0
	_sheet.anchor_left = anchor
	_sheet.anchor_right = anchor
	_sheet.offset_left = -30.0 - PANEL_WIDTH if right else 30.0
	_sheet.offset_right = -30.0 if right else 30.0 + PANEL_WIDTH
	show()
	_slide(true)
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
	portrait.visible = speaker.text == StoryContent.text("Герой")
	if current.get("kind", "speech") == "thought":
		_mode_title.text = StoryContent.text("Мысли")
		speaker.add_theme_color_override("font_color", UiStyle.AMBER)
	else:
		_mode_title.text = StoryContent.text("Разговор")
		speaker.add_theme_color_override("font_color", UiStyle.TEAL)
	line_label.text = str(current.get("text", ""))
	if current.get("show_chapter_goal", false):
		line_label.text += "\n" + GameState.chapter_goal()
	_reveal_progress = 0
	var instant: bool = GameState.settings.reduced_motion or _text_speed() <= 0
	line_label.visible_characters = -1 if instant else 0
	set_process(not instant)
	_transcript.append({"speaker": speaker.text, "text": line_label.text, "kind": current.get("kind", "speech")})
	if _transcript.size() > HISTORY_LIMIT:
		_transcript.pop_front()
	_refresh_history()
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	advance_button = null
	for choice in current.get("choices", []):
		if not GameState.conditions_met(choice.get("conditions", {})):
			continue
		var button := UiStyle.button(str(choice.get("text", "")))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 17)
		button.pressed.connect(_choose.bind(choice))
		actions.add_child(button)
	if actions.get_child_count() == 0:
		var has_next := not str(current.get("next", "")).is_empty()
		advance_button = UiStyle.quiet_button(StoryContent.text("Далее  E / Enter") if has_next else StoryContent.text("Закрыть  E / Enter"), 16)
		advance_button.pressed.connect(advance)
		actions.add_child(advance_button)
	else:
		var first_choice := actions.get_child(0) as Button
		first_choice.grab_focus.call_deferred()


func latest_thought() -> String:
	for index in range(_transcript.size() - 1, -1, -1):
		if _transcript[index].kind == "thought":
			return _transcript[index].text
	return ""


func _text_speed() -> int:
	return int(GameState.settings.get("dialogue_speed", 40))


func _process(delta: float) -> void:
	if not active:
		set_process(false)
		return
	_reveal_progress += delta * _text_speed()
	if int(_reveal_progress) >= line_label.get_total_character_count():
		_reveal_all()
	else:
		line_label.visible_characters = int(_reveal_progress)


func _reveal_all() -> void:
	line_label.visible_characters = -1
	set_process(false)


func _choose(choice: Dictionary) -> void:
	if not active:
		return
	_reveal_all()
	GameState.apply_events(choice.get("events", []))
	_show_node(str(choice.get("next", "")))


func advance() -> void:
	if not active:
		return
	if line_label.visible_characters >= 0:
		_reveal_all()
	elif is_instance_valid(advance_button):
		_show_node(str(current.get("next", "")))


func _input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo \
			and not _history_button.has_focus() \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER] \
			and (is_instance_valid(advance_button) or line_label.visible_characters >= 0):
		get_viewport().set_input_as_handled()
		advance()


func _toggle_history() -> void:
	if not active:
		return
	_history_open = not _history_open
	_refresh_history()


func _refresh_history() -> void:
	var has_history := _transcript.size() > 1
	_history_button.text = StoryContent.text("Скрыть историю") if has_history and _history_open else StoryContent.text("История")
	_history_button.disabled = not has_history
	_log.visible = has_history and _history_open
	_sheet.reset_size()
	if not _log.visible:
		return
	for child in _log_entries.get_children():
		_log_entries.remove_child(child)
		child.queue_free()
	# The active line below the log keeps its own reveal animation.
	for index in range(_transcript.size() - 1):
		var entry := _transcript[index]
		var tint := UiStyle.PAPER if index == _transcript.size() - 2 else UiStyle.MUTED
		_log_entries.add_child(UiStyle.wrapped_label(entry.speaker + " · " + entry.text, 16, tint))
	_scroll_history.call_deferred()


func _scroll_history() -> void:
	if _log.visible:
		_log.scroll_vertical = int(_log.get_v_scroll_bar().max_value)


func _slide(opening: bool) -> void:
	if _tween:
		_tween.kill()
	if GameState.settings.reduced_motion:
		_sheet.offset_bottom = -BOTTOM_MARGIN
		_sheet.modulate.a = 1
		if not opening:
			hide()
		return
	if opening:
		_sheet.offset_bottom = -18
		_sheet.modulate.a = 0
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sheet, "offset_bottom", -BOTTOM_MARGIN if opening else -18.0, 0.21)
	_tween.tween_property(_sheet, "modulate:a", 1.0 if opening else 0.0, 0.17)
	if not opening:
		_tween.finished.connect(hide, CONNECT_ONE_SHOT)


func close_dialogue() -> void:
	if not active:
		return
	active = false
	_reveal_all()
	_slide(false)
	finished.emit()
