extends "res://tests/artist_flow_test.gd"


func mouse_button(point: Vector2, pressed: bool, double_click: bool = false) -> void:
	if pressed:
		var motion := InputEventMouseMotion.new()
		motion.position = root.get_stretch_transform() * point
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		await frames(2)
	var event := InputEventMouseButton.new()
	event.position = root.get_stretch_transform() * point
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.double_click = double_click
	Input.parse_input_event(event)
	await frames(2)


func click(node: Control, double_click: bool = false) -> void:
	var point := node.get_global_rect().get_center()
	await mouse_button(point, true, double_click)
	await mouse_button(point, false)


func drag_window(window: Control, offset: Vector2) -> void:
	var start: Vector2 = window.title.get_global_rect().position + Vector2(32, 12)
	await mouse_button(start, true)
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_stretch_transform() * (start + offset)
	motion.global_position = motion.position
	motion.relative = root.get_stretch_transform().basis_xform(offset)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await frames(3)
	await mouse_button(start + offset, false)


func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	screenshots = OS.get_environment("ZBW_SCREENSHOT_DIR")
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		quit(2)
		return
	state.settings.reduced_motion = true
	if OS.get_environment("ZBW_ARTIST_RESOLUTION") == "1920x1080":
		state.update_setting("fullscreen", true)
	state.begin_new_game()
	state.complete_intro()
	state.apartment_room = "workroom"
	state.player_x = 740.0
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await frames(12)
	room = current_scene
	await action("interact")
	await frames(10)
	var pc: Control = room.desktop.pc
	check(pc.visible and room.overlay == "computer" and not room.player.controls_enabled, "PC opens from the physical workstation")
	check_layout()
	await snapshot("01-desktop")
	var desktop_browser := pc.find_child("DesktopBrowser", true, false) as Button
	await click(desktop_browser)
	check(desktop_browser.button_pressed and not pc.opened.has("browser"), "single click selects a shortcut")
	await click(desktop_browser, true)
	check(pc.opened.has("browser") and pc.browser.current_page() == "start", "double click opens the local browser on its start page")
	if not pc.opened.has("browser"):
		quit(1)
		return
	var browser_window: Control = pc.windows.browser
	var before: Vector2 = browser_window.position
	await drag_window(browser_window, Vector2(-40, 24))
	check(browser_window.position.distance_to(before) > 8.0, "title bar drags window")
	await snapshot("02-browser")
	await click(browser_window.find_child("MaximizeWindow", true, false))
	check(browser_window.maximized and browser_window.position == Vector2.ZERO and is_equal_approx(browser_window.size.x, pc.window_layer.size.x), "maximize fits the desktop area")
	await click(browser_window.find_child("MaximizeWindow", true, false))
	check(not browser_window.maximized and pc.window_layer.get_global_rect().encloses(browser_window.get_global_rect()), "restore stays inside the desktop")
	await click(browser_window.find_child("MinimizeWindow", true, false))
	check(not browser_window.visible and pc.opened.has("browser"), "minimize keeps the browser open")
	await click(pc.find_child("PinnedBrowser", true, false))
	check(browser_window.visible, "taskbar restores a minimized browser")
	await click(pc.find_child("PinnedFiles", true, false))
	check(pc.opened.has("files") and pc.foreground == "files", "file manager opens another window")
	await click(pc.find_child("PinnedBrowser", true, false))
	check(pc.foreground == "browser" and pc.windows.files.visible, "taskbar switches between open windows")
	await click(pc.find_child("StartMenu", true, false))
	check(pc.menu.visible, "application menu opens")
	await click(pc.find_child("StartMenu", true, false))
	check(not pc.menu.visible, "application menu closes")
	for id in ["trash", "settings", "docs", "art"]:
		await click(pc.find_child("StartMenu", true, false))
		await press("StartApp_" + id)
		check(pc.opened.has(id) and pc.windows[id].visible, "application opens: " + id)
		await click(pc.windows[id].find_child("CloseWindow", true, false))
		check(not pc.opened.has(id), "application closes: " + id)
	check(pc.foreground == "browser", "browser returns to the front")
	await press("NewTab")
	check(pc.browser.tabs.size() == 2 and pc.browser.selected == 1, "new browser tab")
	await press("SiteShortcut")
	check(pc.browser.current_page() == "obsidian/home", "site opens inside browser")
	await press("Orders")
	check(pc.browser.current_page() == "obsidian/orders", "site catalog navigation")
	await snapshot("03-orders")
	await press("BrowserBack")
	check(pc.browser.current_page() == "obsidian/home", "back restores history")
	await press("BrowserForward")
	check(pc.browser.current_page() == "obsidian/orders", "forward restores history")
	await press("BrowserRefresh")
	for id in Catalog.ORDERS:
		await press("Order_" + id)
		check(pc.browser.current_page() == "obsidian/detail/" + id and pc.find_child("AcceptOrder", true, false) != null, "detail page for " + id)
		await press("Orders")
	await press("Order_mountains")
	await press("AcceptOrder")
	check(state.artist_order("mountains").status == "ACCEPTED" and pc.find_child("AcceptOrder", true, false) == null, "order accepted once and action removed")
	await press("OrderHistory")
	check(pc.find_child("History_mountains", true, false) != null, "accepted order appears in My Orders")
	await press("CloseTab_1")
	check(pc.browser.tabs.size() == 1 and pc.browser.current_page() == "start", "closing a tab restores another tab")
	pc.browser.address.text = "obsidian.local/orders"
	await press("BrowserGo")
	check(pc.browser.current_page() == "obsidian/orders", "local address resolves")
	pc.browser.address.text = "https://example.invalid"
	await press("BrowserGo")
	check(pc.browser.current_page() == "unavailable", "external URL stays inside fictional browser")
	await click(browser_window.find_child("CloseWindow", true, false))
	check(not browser_window.visible and not pc.opened.has("browser"), "closing app removes its running state")
	var player_x: float = room.player.position.x
	Input.action_press("move_right")
	await frames(8)
	Input.action_release("move_right")
	check(is_equal_approx(player_x, room.player.position.x), "player cannot move while using the PC")
	await action("pause_game")
	check(room.overlay.is_empty() and room.player.controls_enabled and room.player.visible, "Esc exits computer and restores movement")
	check(state.save_game() and state.load_game() and state.artist_order("mountains").status == "ACCEPTED", "order survives save and reload")
	print("COMPUTER_UI failures=", failures)
	quit(0 if failures == 0 else 1)
