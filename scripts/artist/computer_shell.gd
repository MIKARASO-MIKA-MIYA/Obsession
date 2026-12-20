extends Control

const Style = preload("res://scripts/artist/computer_style.gd")
const WindowPanel = preload("res://scripts/artist/computer_window.gd")
const Browser = preload("res://scripts/artist/computer_browser.gd")
const Catalog = preload("res://scripts/artist/catalog.gd")
const Sound = preload("res://scripts/art/redesign_sound.gd")

const APPS := {
	"files": ["Этот компьютер", "computer", "DesktopFiles"],
	"trash": ["Корзина", "trash", "DesktopTrash"],
	"settings": ["Панель управления", "settings", "DesktopSettings"],
	"browser": ["Север · Браузер", "browser", "DesktopBrowser"],
	"art": ["Мои рисунки", "art", "DesktopArt"],
	"docs": ["Документы", "docs", "DesktopDocs"]
}

var desktop_area: Control
var window_layer: Control
var menu: PanelContainer
var running: HBoxContainer
var clock: Label
var network: Button
var sound: Button
var shortcuts: Dictionary = {}
var windows: Dictionary = {}
var opened: Dictionary = {}
var task_buttons: Dictionary = {}
var foreground := ""
var browser: Control
var system_section := "display"
var gallery_selection := ""


func _ready() -> void:
	UiStyle.full_rect(self)
	mouse_filter = MOUSE_FILTER_STOP
	var wallpaper := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/desktop_wallpaper.gdshader")
	wallpaper.material = material
	wallpaper.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(wallpaper)
	UiStyle.full_rect(wallpaper)
	desktop_area = Control.new()
	desktop_area.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(desktop_area)
	UiStyle.full_rect(desktop_area)
	desktop_area.offset_bottom = -48
	var icons := UiStyle.vbox(5)
	icons.position = Vector2(14, 16)
	icons.mouse_filter = MOUSE_FILTER_IGNORE
	desktop_area.add_child(icons)
	for id in APPS:
		_shortcut(icons, id)
	window_layer = Control.new()
	window_layer.name = "ComputerWindows"
	window_layer.mouse_filter = MOUSE_FILTER_IGNORE
	desktop_area.add_child(window_layer)
	UiStyle.full_rect(window_layer)
	window_layer.resized.connect(_fit_windows)
	_build_taskbar()
	_build_menu()
	hide()


func _shortcut(parent: Control, id: String) -> void:
	var spec: Array = APPS[id]
	var button := Style.button(StoryContent.text("Панель\nуправления") if id == "settings" else StoryContent.text("Север\nБраузер") if id == "browser" else StoryContent.text(spec[0]), false, true)
	button.name = spec[2]
	button.custom_minimum_size = Vector2(116, 96)
	button.icon = Style.icon(spec[1])
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 46)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", Style.box(Color.TRANSPARENT, Color.TRANSPARENT, 5, 4))
	button.add_theme_stylebox_override("hover", Style.box(Color(0.3, 0.59, 0.85, 0.22), Color(0.65, 0.83, 0.96, 0.33), 5, 4))
	button.toggle_mode = true
	button.pressed.connect(_select_shortcut.bind(id))
	button.gui_input.connect(_desktop_shortcut_input.bind(id))
	button.tooltip_text = StoryContent.text("Открыть двойным нажатием · ") + StoryContent.text(spec[0])
	parent.add_child(button)
	shortcuts[id] = button


func _select_shortcut(id: String) -> void:
	for key in shortcuts:
		shortcuts[key].set_pressed_no_signal(key == id)


func _desktop_shortcut_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
		open_app(id)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		open_app(id)


func _build_taskbar() -> void:
	var taskbar := Style.panel(Color("10263e"), Color("4c6d8b"), 0, 5)
	taskbar.name = "ComputerTaskbar"
	add_child(taskbar)
	taskbar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	taskbar.offset_top = -48
	var row := UiStyle.hbox(6)
	taskbar.add_child(row)
	var start := _task_button(row, "StartMenu", "start", StoryContent.text("Меню приложений"))
	start.pressed.connect(func(): menu.visible = not menu.visible; Sound.play(self, "click", "UI", -23.0))
	for id in ["browser", "files"]:
		var button := _task_button(row, "PinnedBrowser" if id == "browser" else "PinnedFiles", APPS[id][1], StoryContent.text(APPS[id][0]))
		button.toggle_mode = true
		button.pressed.connect(_task_clicked.bind(id))
		task_buttons[id] = button
	running = UiStyle.hbox(6)
	running.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(running)
	sound = _task_button(row, "SystemSound", "sound", StoryContent.text("Звук"))
	sound.pressed.connect(_open_system.bind("audio"))
	network = _task_button(row, "SystemNetwork", "network", StoryContent.text("Подключение"))
	network.pressed.connect(_open_system.bind("network"))
	clock = Style.label("", 17, Style.LIGHT)
	clock.custom_minimum_size.x = 70
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(clock)
	var exit := Style.button(StoryContent.text("Выйти · Esc"), false, true)
	exit.name = "ExitComputer"
	row.add_child(exit)
	exit.pressed.connect(func(): get_parent().close_desktop())


func _task_button(parent: Control, node_name: String, icon_id: String, hint: String) -> Button:
	var button := Style.button("", false, true)
	button.name = node_name
	button.icon = Style.icon(icon_id)
	button.add_theme_constant_override("icon_max_width", 25)
	button.custom_minimum_size = Vector2(44, 34)
	button.tooltip_text = hint
	parent.add_child(button)
	return button


func _build_menu() -> void:
	menu = Style.panel(Color("182f4b"), Color("5c86ab"), 8, 15)
	menu.name = "ApplicationsMenu"
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	menu.offset_left = 7
	menu.offset_bottom = -54
	menu.offset_top = -405
	menu.offset_right = 290
	var column := UiStyle.vbox(5)
	menu.add_child(column)
	column.add_child(Style.label(StoryContent.text("Линия"), 26, Style.LIGHT))
	for id in APPS:
		var button := Style.button(StoryContent.text(APPS[id][0]), false, true)
		button.name = "StartApp_" + id
		button.icon = Style.icon(APPS[id][1])
		button.add_theme_constant_override("icon_max_width", 24)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(open_app.bind(id))
		column.add_child(button)
	menu.hide()


func start_session() -> void:
	show()
	menu.hide()
	for id in windows:
		windows[id].hide()
	opened.clear()
	foreground = ""
	for id in shortcuts:
		shortcuts[id].set_pressed_no_signal(false)
	_refresh_tasks()
	clock.text = Style.clock_text()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock.text = Style.clock_text()
	network.tooltip_text = StoryContent.text("Локальная игровая сеть · ") + WalletAdapter.detail
	sound.tooltip_text = StoryContent.text("Общая громкость · %d%%") % roundi(float(GameState.settings.volume) * 100.0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
	if menu.visible and menu.get_global_rect().has_point(point):
		return
	var children := window_layer.get_children()
	children.reverse()
	for window in children:
		if window.visible and window.get_global_rect().has_point(point):
			_focus_window(window.get_meta("app"))
			menu.hide()
			return
	if menu.visible and desktop_area.get_global_rect().has_point(point):
		menu.hide()


func _task_clicked(id: String) -> void:
	if foreground == id and opened.has(id) and windows[id].visible:
		_minimize(id)
	else:
		open_app(id)


func open_app(id: String) -> void:
	menu.hide()
	if not windows.has(id):
		_create_window(id)
	var window: Control = windows[id]
	opened[id] = true
	window.show()
	window.fit_bounds()
	if id == "browser":
		browser._render_page()
	else:
		_render_utility(id)
	_focus_window(id)
	Sound.play(self, "key", "UI", -22.0)


func _create_window(id: String) -> void:
	var window := WindowPanel.new()
	window.name = "Window_" + id
	window.set_meta("app", id)
	window_layer.add_child(window)
	window.setup(StoryContent.text(APPS[id][0]), APPS[id][1], Vector2(1112, 644) if id == "browser" else Vector2(680, 455))
	window.position = Vector2(142, 12) if id == "browser" else Vector2(255 + windows.size() * 12, 84 + windows.size() * 9)
	window.minimize_requested.connect(_minimize.bind(id))
	window.close_requested.connect(_close.bind(id))
	windows[id] = window
	if id == "browser":
		browser = Browser.new()
		browser.name = "ComputerBrowser"
		browser.caption_changed.connect(window.set_caption)
		window.content.add_child(browser)
	window.fit_bounds()


func _focus_window(id: String) -> void:
	if foreground == id:
		return
	foreground = id
	window_layer.move_child(windows[id], -1)
	_refresh_tasks()


func _minimize(id: String) -> void:
	windows[id].hide()
	if foreground == id:
		_focus_top()
	Sound.play(self, "click", "UI", -23.0)
	_refresh_tasks()


func _close(id: String) -> void:
	opened.erase(id)
	windows[id].hide()
	if foreground == id:
		_focus_top()
	Sound.play(self, "click", "UI", -23.0)
	_refresh_tasks()


func _focus_top() -> void:
	foreground = ""
	var children := window_layer.get_children()
	children.reverse()
	for window in children:
		if window.visible:
			foreground = window.get_meta("app")
			return


func _refresh_tasks() -> void:
	for child in running.get_children():
		running.remove_child(child)
		child.queue_free()
	for id in ["browser", "files"]:
		var button: Button = task_buttons[id]
		button.set_pressed_no_signal(id == foreground)
		button.modulate = Color.WHITE if opened.has(id) else Color(0.76, 0.83, 0.91)
	for id in opened:
		if id in ["browser", "files"]:
			continue
		var button := _task_button(running, "Task_" + id, APPS[id][1], StoryContent.text(APPS[id][0]))
		button.toggle_mode = true
		button.set_pressed_no_signal(id == foreground)
		button.pressed.connect(_task_clicked.bind(id))


func _fit_windows() -> void:
	for window in windows.values():
		window.fit_bounds()


func _utility_button(parent: Control, node_name: String, label: String, action: Callable) -> void:
	var button := Style.button(label)
	button.name = node_name
	button.pressed.connect(action)
	parent.add_child(button)


func _render_utility(id: String) -> void:
	var window: Control = windows[id]
	for child in window.content.get_children():
		window.content.remove_child(child)
		child.queue_free()
	var column := UiStyle.vbox(12)
	window.content.add_child(Style.scroll(UiStyle.margin(column, 20)))
	column.add_child(Style.label(StoryContent.text(APPS[id][0]), 26))
	match id:
		"files":
			column.add_child(Style.label(StoryContent.text("Личные файлы · Мастерская"), 15, Style.MUTED))
			_utility_button(column, "OpenArtFolder", StoryContent.text("Мои рисунки"), open_app.bind("art"))
			_utility_button(column, "OpenDocsFolder", StoryContent.text("Документы"), open_app.bind("docs"))
		"trash":
			column.add_child(Style.label(StoryContent.text("Корзина пуста."), 17, Style.MUTED))
		"docs":
			var messages: Array = StoryContent.read_dictionary("res://data/phone.json").get("messages", [])
			for message in messages:
				var panel := Style.panel()
				column.add_child(panel)
				var details := UiStyle.vbox(6)
				panel.add_child(details)
				details.add_child(Style.label(str(message.sender), 18))
				details.add_child(Style.label(str(message.text), 16, Style.MUTED, true))
		"settings":
			_draw_system(column)
		"art":
			_draw_gallery(column)


func _open_system(section: String) -> void:
	system_section = section
	open_app("settings")


func _system_section(section: String) -> void:
	system_section = section
	_render_utility("settings")


func _draw_system(column: VBoxContainer) -> void:
	var tabs := UiStyle.hbox(8)
	column.add_child(tabs)
	for entry in [["display", StoryContent.text("Экран")], ["audio", StoryContent.text("Звук")], ["network", StoryContent.text("Подключение")]]:
		var button := Style.button(entry[1], entry[0] == system_section)
		button.pressed.connect(_system_section.bind(entry[0]))
		tabs.add_child(button)
	match system_section:
		"display":
			column.add_child(Style.label(StoryContent.text("Линия · игровой рабочий стол"), 19))
			column.add_child(Style.label(StoryContent.text("Рабочее пространство: %d × %d") % [int(size.x), int(size.y)], 16, Style.MUTED))
		"audio":
			for entry in [[StoryContent.text("Общая громкость"), "volume"], [StoryContent.text("Музыка"), "music_volume"], [StoryContent.text("Эффекты"), "effects_volume"]]:
				column.add_child(Style.label("%s · %d%%" % [entry[0], roundi(float(GameState.settings.get(entry[1], 1.0)) * 100.0)], 17))
			column.add_child(Style.label(StoryContent.text("Уровни берутся из настроек игры."), 14, Style.MUTED))
		"network":
			column.add_child(Style.label(StoryContent.text("Север открывает только внутренние страницы Obsession."), 16, Style.INK, true))
			column.add_child(Style.label("Zcash Testnet · " + WalletAdapter.detail, 16, Style.MUTED, true))


func _draw_gallery(column: VBoxContainer) -> void:
	if not gallery_selection.is_empty() and GameState.artist_order(gallery_selection).status in Catalog.FINISHED:
		_utility_button(column, "GalleryBack", StoryContent.text("← Все рисунки"), func(): gallery_selection = ""; _render_utility("art"))
		column.add_child(Style.picture(gallery_selection, 280))
		column.add_child(Style.label(StoryContent.text(Catalog.ORDERS[gallery_selection].title), 19))
		return
	var found := false
	for id in Catalog.ORDERS:
		if GameState.artist_order(id).status not in Catalog.FINISHED:
			continue
		found = true
		var panel := Style.panel()
		column.add_child(panel)
		var details := UiStyle.vbox(6)
		panel.add_child(details)
		details.add_child(Style.picture(id, 125))
		_utility_button(details, "Gallery_" + id, StoryContent.text(Catalog.ORDERS[id].title), _gallery_open.bind(id))
	if not found:
		column.add_child(Style.label(StoryContent.text("Завершённые рисунки появятся здесь."), 16, Style.MUTED))


func _gallery_open(id: String) -> void:
	gallery_selection = id
	_render_utility("art")
