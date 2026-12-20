extends VBoxContainer

signal caption_changed(caption: String)

const Style = preload("res://scripts/artist/computer_style.gd")
const Site = preload("res://scripts/artist/computer_site.gd")
const Sound = preload("res://scripts/art/redesign_sound.gd")
const MAX_TABS := 5

var tabs: Array[Dictionary] = []
var selected := 0
var recent: Array[String] = []
var site: Control
var address: LineEdit
var tab_strip: HBoxContainer
var back: Button
var forward: Button
var start_page: ScrollContainer
var start_body: VBoxContainer


func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var tabs_panel := Style.panel(Color("c6d5e6"), Color("c6d5e6"), 0, 5)
	add_child(tabs_panel)
	tab_strip = UiStyle.hbox(4)
	tabs_panel.add_child(tab_strip)
	var navigation := Style.panel(Style.PAPER, Style.LINE, 0, 6)
	add_child(navigation)
	var row := UiStyle.hbox(5)
	navigation.add_child(row)
	back = _button(row, "BrowserBack", "←", _go_history.bind(-1))
	back.tooltip_text = StoryContent.text("Назад")
	forward = _button(row, "BrowserForward", "→", _go_history.bind(1))
	forward.tooltip_text = StoryContent.text("Вперёд")
	var refresh := _button(row, "BrowserRefresh", "↻", _render_page)
	refresh.tooltip_text = StoryContent.text("Обновить страницу")
	address = Style.input_field(StoryContent.text("obsidian.local или поиск"))
	address.name = "BrowserAddress"
	address.size_flags_horizontal = SIZE_EXPAND_FILL
	address.text_submitted.connect(_submit_address)
	row.add_child(address)
	_button(row, "BrowserGo", StoryContent.text("Перейти"), func(): _submit_address(address.text))
	var page_background := Style.panel(Style.SURFACE, Style.LINE, 0, 0)
	page_background.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(page_background)
	var page_area := UiStyle.vbox(0)
	page_background.add_child(page_area)
	start_body = UiStyle.vbox(18)
	start_body.custom_minimum_size.x = 650
	var center := CenterContainer.new()
	center.add_child(UiStyle.margin(start_body, 26))
	start_page = Style.scroll(center)
	page_area.add_child(start_page)
	site = Site.new()
	site.name = "ObsidianSite"
	page_area.add_child(site)
	site.route_requested.connect(func(route: String): navigate("obsidian/" + route))
	_new_tab()


func _button(parent: Control, id: String, text: String, action: Callable, accent: bool = false) -> Button:
	var button := Style.button(text, accent)
	button.name = id
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func current_page() -> String:
	var tab := tabs[selected]
	return tab.history[tab.index]


func navigate(page: String) -> void:
	var tab := tabs[selected]
	if current_page() != page:
		tab.history.resize(int(tab.index) + 1)
		tab.history.append(page)
		tab.index += 1
	if page.begins_with("obsidian/"):
		GameState.request_story("platform_discovered")
		recent.erase(page)
		recent.push_front(page)
		if recent.size() > 4:
			recent.pop_back()
	Sound.play(self, "key", "UI", -23.0)
	_render_page()


func _new_tab() -> void:
	if tabs.size() >= MAX_TABS:
		return
	tabs.append({"history": ["start"], "index": 0})
	selected = tabs.size() - 1
	_render_page()


func _close_tab(index: int) -> void:
	if tabs.size() == 1:
		tabs[0] = {"history": ["start"], "index": 0}
	else:
		tabs.remove_at(index)
		if index < selected:
			selected -= 1
		selected = mini(selected, tabs.size() - 1)
	_render_page()


func _select_tab(index: int) -> void:
	selected = index
	_render_page()


func _go_history(direction: int) -> void:
	var tab := tabs[selected]
	tab.index = clampi(int(tab.index) + direction, 0, tab.history.size() - 1)
	_render_page()


func _render_tabs() -> void:
	for child in tab_strip.get_children():
		tab_strip.remove_child(child)
		child.queue_free()
	for index in tabs.size():
		var tab := tabs[index]
		var group := UiStyle.hbox(2)
		tab_strip.add_child(group)
		var text := StoryContent.text("Новая вкладка") if tab.history[tab.index] == "start" else "Obsidian Arts" if str(tab.history[tab.index]).begins_with("obsidian/") else StoryContent.text("Поиск")
		var button := _button(group, "BrowserTab_%d" % index, text, _select_tab.bind(index), index == selected)
		button.custom_minimum_size.x = 112
		var close := _button(group, "CloseTab_%d" % index, "×", _close_tab.bind(index))
		close.tooltip_text = StoryContent.text("Закрыть вкладку")
	var add := _button(tab_strip, "NewTab", "+", _new_tab)
	add.tooltip_text = StoryContent.text("Новая вкладка")
	add.disabled = tabs.size() >= MAX_TABS


func _submit_address(value: String) -> void:
	var query := value.strip_edges().to_lower().trim_prefix("https://").trim_prefix("http://")
	if query.is_empty() or query == "sever.local" or query == "sever.local/start":
		navigate("start")
	elif query == "obsidian.local" or query == "obsidian.local/" or query.contains("obsidian arts") or query == "obsidian":
		navigate("obsidian/home")
	elif query.begins_with("obsidian.local/"):
		var path := query.trim_prefix("obsidian.local/")
		var sections := ["home", "orders", "history", "messages", "portfolio", "payments", "profile"]
		if path in sections or ((path.begins_with("detail/") or path.begins_with("art/") or path.begins_with("message/")) and path.get_slice("/", 1) in ["mountains", "city", "emotion"]):
			navigate("obsidian/" + path)
		else:
			navigate("unavailable")
	elif query.contains("заказ") or query.contains("рисов") or query.contains("freelance") \
			or query.contains("commission") or query.contains("draw"):
		navigate("obsidian/orders")
	else:
		navigate("unavailable")
	address.release_focus()


func _render_page() -> void:
	if tabs.is_empty():
		return
	_render_tabs()
	var tab := tabs[selected]
	back.disabled = tab.index == 0
	forward.disabled = tab.index >= tab.history.size() - 1
	var page := current_page()
	var is_site := page.begins_with("obsidian/")
	site.visible = is_site
	start_page.visible = not is_site
	if is_site:
		var route := page.trim_prefix("obsidian/")
		address.text = "obsidian.local/" + route
		caption_changed.emit(StoryContent.text("Север · Obsidian Arts"))
		site.show_route(route)
		return
	address.text = "sever.local/start" if page == "start" else "sever.local/search"
	caption_changed.emit(StoryContent.text("Север · Новая вкладка") if page == "start" else StoryContent.text("Север · Поиск"))
	for child in start_body.get_children():
		start_body.remove_child(child)
		child.queue_free()
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 18
	start_body.add_child(spacer)
	var heading := Style.label(StoryContent.text("СЕВЕР"), 43, Style.BLUE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_body.add_child(heading)
	var tagline := Style.label(StoryContent.text("Поиск по игровым сайтам"), 16, Style.MUTED)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_body.add_child(tagline)
	var search := Style.input_field(StoryContent.text("Найти заказ или открыть сайт"))
	search.name = "BrowserSearch"
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	search.text_submitted.connect(_submit_address)
	start_body.add_child(search)
	if page == "unavailable":
		start_body.add_child(Style.label(StoryContent.text("Страница не найдена. Доступны только внутренние сайты игры."), 15, Style.MUTED, true))
	var shortcuts := Style.panel(Style.PAPER, Style.LINE, 10, 16)
	start_body.add_child(shortcuts)
	var column := UiStyle.vbox(9)
	shortcuts.add_child(column)
	column.add_child(Style.label(StoryContent.text("Быстрый доступ"), 17))
	var open := _button(column, "SiteShortcut", "Obsidian Arts · obsidian.local", navigate.bind("obsidian/home"), true)
	open.icon = Style.icon("site")
	open.add_theme_constant_override("icon_max_width", 24)
	column.add_child(Style.label(StoryContent.text("Последние посещения"), 16, Style.MUTED))
	if recent.is_empty():
		column.add_child(Style.label(StoryContent.text("Здесь появятся посещённые игровые страницы."), 14, Style.MUTED, true))
	for index in recent.size():
		var url: String = recent[index]
		_button(column, "Recent_%d" % index, "obsidian.local/" + url.trim_prefix("obsidian/"), navigate.bind(url))
