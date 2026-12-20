extends Control

signal closed
signal artwork_completed
signal world_occlusion_changed(occluded: bool)

const Catalog = preload("res://scripts/artist/catalog.gd")
const Sound = preload("res://scripts/art/redesign_sound.gd")
const ArtCanvas = preload("res://scripts/artist/canvas.gd")
const ComputerShell = preload("res://scripts/artist/computer_shell.gd")

var body: VBoxContainer
var shell_margin: MarginContainer
var editor: Control
var timer_label: Label
var pigment_swatch: ColorRect
var active := ""
var page := "easel"
var note := ""
var fading := false
var transition: Tween
var at_easel := false
var easel_thought := ""
var computer_hum: AudioStreamPlayer
var backdrop: ColorRect
var pc: Control

# The physical workbench and the computer share the existing scene lifecycle.
var busy: bool:
	get:
		return is_instance_valid(pc) and is_instance_valid(pc.browser) and pc.browser.site.busy


func _ready() -> void:
	UiStyle.full_rect(self)
	backdrop = ColorRect.new()
	backdrop.color = Color(0.055, 0.073, 0.09, 0.69)
	add_child(backdrop)
	UiStyle.full_rect(backdrop)
	var shell := UiStyle.vbox(12)
	shell_margin = UiStyle.margin(shell, 24)
	shell_margin.add_theme_constant_override("margin_bottom", 100)
	add_child(shell_margin)
	UiStyle.full_rect(shell_margin)
	var header := UiStyle.hbox(14)
	shell.add_child(header)
	var header_title := MenuStyle.label(StoryContent.text("Мастерская · мольберт"), 27, MenuStyle.PAPER, true)
	header_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(header_title)
	var close := UiStyle.quiet_button(StoryContent.text("Выйти  Esc"), 16)
	close.name = "ExitDesktop"
	close.pressed.connect(close_desktop)
	header.add_child(close)
	shell.add_child(MenuStyle.rule())
	body = UiStyle.vbox(9)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	shell.add_child(body)
	pc = ComputerShell.new()
	pc.name = "ComputerShell"
	add_child(pc)
	computer_hum = AudioStreamPlayer.new()
	computer_hum.bus = &"Ambience"
	computer_hum.stream = Sound.make("computer")
	computer_hum.volume_db = -28.0
	add_child(computer_hum)
	hide()


func open_desktop(easel: bool = false, initial_page: String = "") -> void:
	at_easel = easel
	note = ""
	fading = false
	backdrop.visible = easel
	shell_margin.visible = easel
	_clear_body()
	if easel:
		pc.hide()
		page = initial_page if not initial_page.is_empty() else "easel"
		_render()
	else:
		page = "desktop"
		pc.start_session()
	show()
	if not easel and AudioServer.get_driver_name() != "Dummy":
		computer_hum.play()
	Sound.play(self, "key")
	_fade(1.0, 0.0)
	if not easel:
		if GameState.settings.reduced_motion:
			world_occlusion_changed.emit(true)
		else:
			transition.finished.connect(func(): world_occlusion_changed.emit(true), CONNECT_ONE_SHOT)


func _input(event: InputEvent) -> void:
	if not at_easel and is_visible_in_tree() and event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_desktop()


func close_desktop() -> void:
	if fading or not visible:
		return
	world_occlusion_changed.emit(false)
	computer_hum.stop()
	_flush_editor()
	if is_instance_valid(editor):
		editor.set_process(false)
		editor.mouse_filter = MOUSE_FILTER_IGNORE
	if GameState.settings.reduced_motion:
		hide()
		closed.emit()
		return
	fading = true
	_fade(0.0, modulate.a)
	transition.finished.connect(func(): hide(); fading = false; closed.emit(), CONNECT_ONE_SHOT)


func _fade(to: float, from: float) -> void:
	if transition:
		transition.kill()
	modulate.a = from
	if GameState.settings.reduced_motion:
		modulate.a = to
		return
	transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	transition.tween_property(self, "modulate:a", to, 0.20)


func _flush_editor() -> void:
	if is_instance_valid(editor):
		editor.flush()
		editor.dragging = false


func _navigate(next_page: String) -> void:
	if fading:
		return
	Sound.play(self, "key", "UI", -20.0)
	_flush_editor()
	page = next_page
	note = ""
	_render()


func _button(parent: Control, id: String, title: String, callback: Callable) -> Button:
	var button := UiStyle.quiet_button(title, 16)
	button.name = id
	parent.add_child(button)
	button.pressed.connect(func(): Sound.play(self, "click"))
	button.pressed.connect(callback)
	button.disabled = false
	return button


func _text(parent: Control, message: String, size_hint: int = 17) -> void:
	parent.add_child(UiStyle.wrapped_label(message, size_hint))


func _clear_body() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	editor = null
	timer_label = null
	pigment_swatch = null


func _render() -> void:
	_clear_body()
	if not note.is_empty():
		_text(body, note, 15)
	match page:
		"easel": _draw_easel()
		"portfolio": _draw_portfolio()
		"detail": _draw_detail()
		"editor": _draw_editor()


func _open_order(id: String) -> void:
	active = id
	_navigate("detail")


func _draw_easel() -> void:
	_text(body, StoryContent.text("Мольберт"), 30)
	var found := false
	for id in Catalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status not in ["ACCEPTED", "DRAWING", "FAILED"]:
			continue
		found = true
		var label: String = {"ACCEPTED": StoryContent.text("Начать работу"), "DRAWING": StoryContent.text("Продолжить"), "FAILED": StoryContent.text("Время вышло · повторить")}[order.status]
		_button(body, "Paint_" + id, label + " · " + StoryContent.text(Catalog.ORDERS[id].title), _paint.bind(id, order.status))
	if not found:
		_text(body, StoryContent.text("Возьмите бриф на компьютере. Готовую работу можно отправить там же."))


func _paint(id: String, status: String) -> void:
	if not at_easel:
		return
	active = id
	if status == "DRAWING":
		_navigate("editor")
	else:
		_change("DRAWING")


func _draw_portfolio() -> void:
	_text(body, StoryContent.text("Портфолио · готовые работы"), 25)
	var row := UiStyle.hbox(12)
	body.add_child(row)
	for id in Catalog.ORDERS:
		if GameState.artist_order(id).status not in Catalog.FINISHED:
			continue
		var entry := UiStyle.vbox(8)
		entry.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(entry)
		var image := ArtCanvas.new()
		image.custom_minimum_size.y = 176
		image.configure(id, {}, true)
		entry.add_child(image)
		_text(entry, StoryContent.text(Catalog.LABELS[GameState.artist_order(id).status]), 15)
		_button(entry, "Portfolio_" + id, StoryContent.text(Catalog.ORDERS[id].title), _open_order.bind(id))
	if row.get_child_count() == 0:
		_text(body, StoryContent.text("Завершённые иллюстрации появятся здесь."))


func _draw_detail() -> void:
	var order := GameState.artist_order(active)
	if order.status not in Catalog.FINISHED:
		_navigate("portfolio")
		return
	_text(body, StoryContent.text(Catalog.ORDERS[active].title), 27)
	var artwork := ArtCanvas.new()
	artwork.name = "CompletedArtwork"
	artwork.custom_minimum_size.y = 195
	artwork.size_flags_vertical = SIZE_EXPAND_FILL
	artwork.configure(active, {}, true)
	body.add_child(artwork)
	_button(body, "EaselPortfolioBack", StoryContent.text("← Портфолио"), _navigate.bind("portfolio"))


func _change(target: String) -> void:
	if not GameState.artist_transition(active, target):
		note = StoryContent.text("Не удалось сохранить изменение. Повторите.")
		_render()
	else:
		_navigate("editor")


func _draw_editor() -> void:
	var order := GameState.artist_order(active)
	var spec: Dictionary = Catalog.ORDERS[active]
	var heading := UiStyle.hbox(14)
	body.add_child(heading)
	var title := MenuStyle.label(StoryContent.text(spec.title), 32, UiStyle.PAPER, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	timer_label = UiStyle.label("", 18, UiStyle.PAPER)
	timer_label.name = "DrawingProgress"
	heading.add_child(timer_label)

	var workspace := UiStyle.hbox(18)
	workspace.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(workspace)
	editor = ArtCanvas.new()
	editor.name = "DrawingCanvas"
	editor.size_flags_horizontal = SIZE_EXPAND_FILL
	editor.custom_minimum_size.y = 250
	workspace.add_child(editor)

	var rail := UiStyle.scene_panel()
	rail.custom_minimum_size.x = 274
	workspace.add_child(rail)
	workspace.move_child(rail, 0)
	var notes_column := UiStyle.vbox(8)
	rail.add_child(UiStyle.margin(notes_column, 12))
	var notes_scroll := ScrollContainer.new()
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notes_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	notes_column.add_child(notes_scroll)
	var notes := UiStyle.vbox(9)
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	notes_scroll.add_child(notes)
	notes.add_child(UiStyle.label(StoryContent.text("Бриф"), 23, UiStyle.AMBER))
	_text(notes, StoryContent.text(spec.brief), 18)
	notes.add_child(MenuStyle.rule())
	var brush := UiStyle.hbox(12)
	notes.add_child(brush)
	brush.add_child(UiStyle.label(StoryContent.text("Кисть"), 21, UiStyle.PAPER))
	pigment_swatch = ColorRect.new()
	pigment_swatch.custom_minimum_size = Vector2(26, 14)
	pigment_swatch.size_flags_vertical = SIZE_SHRINK_CENTER
	pigment_swatch.mouse_filter = MOUSE_FILTER_IGNORE
	pigment_swatch.tooltip_text = StoryContent.text("Цвет текущего мазка")
	brush.add_child(pigment_swatch)
	var instructions := UiStyle.wrapped_label(StoryContent.text("Удерживайте ЛКМ и ведите кисть к светлому кольцу. Между группами отпускайте кнопку."), 16)
	instructions.visible = int(order.group) == 0
	notes.add_child(instructions)
	editor.checkpoint.connect(func(group: int, _point: int, _seconds: float, _started: bool):
		instructions.visible = group == 0)
	var feedback := UiStyle.wrapped_label(StoryContent.text("Esc — вернуться к мольберту."), 16, UiStyle.MUTED)
	feedback.custom_minimum_size.y = 42
	notes.add_child(feedback)
	editor.brush_feedback.connect(func(off_route: bool):
		feedback.text = StoryContent.text("Вернитесь к последней точке контура.") if off_route else StoryContent.text("Esc — вернуться к мольберту.")
		feedback.add_theme_color_override("font_color", UiStyle.AMBER if off_route else UiStyle.MUTED))
	if not easel_thought.is_empty():
		notes_column.add_child(MenuStyle.rule())
		var thought := UiStyle.vbox(4)
		thought.name = "EaselThought"
		notes_column.add_child(thought)
		thought.add_child(MenuStyle.label(StoryContent.text("Мысли"), 18, UiStyle.AMBER, true))
		thought.add_child(UiStyle.wrapped_label(easel_thought, 15, UiStyle.PAPER))
		var portrait := TextureRect.new()
		portrait.name = "EaselPortrait"
		portrait.texture = preload("res://assets/art/redesign/hero_portrait.png")
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size.y = 86
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		thought.add_child(portrait)
	editor.configure(active, order, false)
	editor.checkpoint.connect(_checkpoint)
	editor.clock_changed.connect(_clock)
	_clock(editor.seconds, editor.started)


func _clock(seconds: float, started: bool) -> void:
	if not is_instance_valid(timer_label):
		return
	var pigments: Array = ArtCanvas.PALETTES[active]
	pigment_swatch.color = Color(pigments[mini(editor.group, pigments.size() - 1)])
	var limit: int = Catalog.ORDERS[active].seconds
	var time := StoryContent.text("без таймера") if limit == 0 else StoryContent.text("%d с%s") % [ceili(seconds), "" if started else StoryContent.text(" · до первого мазка")]
	timer_label.text = StoryContent.text("%d%% · Группы %d / %d · %s") % [editor.percent(), editor.group, Catalog.PATHS[active].size(), time]
	timer_label.add_theme_color_override("font_color", UiStyle.AMBER if limit > 0 and seconds <= 10 else UiStyle.PAPER)


func _checkpoint(group: int, point: int, seconds: float, started: bool) -> void:
	if GameState.artist_order(active).status != "DRAWING":
		return
	if not GameState.artist_checkpoint(active, group, point, seconds, started):
		note = StoryContent.text("Не удалось сохранить рисунок.")
		_show_result.call_deferred(active)
		return
	_clock(seconds, started)
	var status := str(GameState.artist_order(active).status)
	if status == "COMPLETED":
		if not GameState.settings.reduced_motion:
			var animation := create_tween()
			animation.tween_property(editor, "modulate:a", 0.35, 0.25)
			animation.finished.connect(_show_result.bind(active), CONNECT_ONE_SHOT)
		else:
			_show_result.call_deferred(active)
	elif status == "FAILED":
		_show_result.call_deferred(active)


func _show_result(id: String) -> void:
	if active == id and page == "editor":
		if GameState.artist_order(id).status == "COMPLETED":
			Sound.play(self, "finish", "UI", -13.0)
			artwork_completed.emit()
			close_desktop()
		else:
			page = "easel"
			_render()
