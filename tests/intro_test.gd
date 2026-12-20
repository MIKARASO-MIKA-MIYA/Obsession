extends SceneTree

const EXPECTED_LINES := [
	"Раньше я рисовал каждый день. Потом всё время забирала работа.",
	"Вчера мне сообщили, что я уволен.",
	"Зарплаты хватит на аренду. А что будет потом, я пока не знаю.",
	"Может, пора снова взять в руки кисть."
]

var failures := 0
var state: Node


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	if not condition:
		failures += 1


func wait_for(condition: Callable, seconds: float = 5.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return bool(condition.call())


func press_key(key: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	event = InputEventKey.new()
	event.keycode = key
	event.pressed = false
	Input.parse_input_event(event)


func click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = false
	Input.parse_input_event(event)


func _start_intro() -> Node:
	state.begin_new_game()
	change_scene_to_file("res://scenes/intro/intro.tscn")
	await scene_changed
	await process_frame
	return current_scene


func _run() -> void:
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		printerr("Set ZBW_TEST_DATA_DIR to a fresh directory.")
		quit(2)
		return
	state = root.get_node("GameState")
	state.settings.reduced_motion = false
	var intro := await _start_intro()
	check(intro.lines == EXPECTED_LINES, "verbatim artist prologue")
	check(intro.get_node("Black").color == Color.BLACK, "pure black background")
	var font: Font = intro.line_label.get_theme_font("font")
	var has_glyphs := font.get_font_name().contains("Cormorant Garamond")
	for line in EXPECTED_LINES:
		for i in line.length():
			has_glyphs = has_glyphs and font.has_char(line.unicode_at(i))
	check(has_glyphs, "bundled serif font contains all monologue glyphs")
	check(intro.vibration.stream != null, "vibration audio resource loaded")
	check(intro.reading_seconds(EXPECTED_LINES[0]) > intro.reading_seconds(EXPECTED_LINES[1]), "reading time depends on length")
	check(intro.line_label.modulate.a < 0.1, "starts in darkness")
	await create_timer(0.45).timeout
	check(intro.line_label.modulate.a > 0.1 and intro.line_label.modulate.a < 0.9, "text fades in as a whole")
	await create_timer(0.85).timeout
	check(intro.line_label.modulate.a > 0.98 and intro.line_label.text == EXPECTED_LINES[0], "full text holds")

	Engine.time_scale = 6.0
	click()
	for i in 8:
		press_key(KEY_SPACE)
		press_key(KEY_ENTER)
		click()
	check(await wait_for(func(): return intro.line_index == 1), "left click advances exactly one block despite repeated input")
	check(intro.line_label.text == EXPECTED_LINES[1], "second block displayed")
	press_key(KEY_SPACE, true)
	await process_frame
	check(intro.line_index == 1 and intro.line_label.visible, "key echo ignored")
	press_key(KEY_SPACE)
	check(await wait_for(func(): return intro.line_index == 2), "Space advances")
	press_key(KEY_ENTER)
	check(await wait_for(func(): return intro.line_index == 3), "Enter advances")
	press_key(KEY_ESCAPE)
	press_key(KEY_ESCAPE)
	var skipped := await wait_for(func(): return current_scene != null and current_scene.name == "Apartment", 20.0)
	check(skipped, "Esc skips to apartment once")
	if not skipped:
		quit(1)
		return
	check(state.has_flag("intro_completed") and state.location == "apartment" and state.has_save(), "skip preserves existing save flow")
	check(current_scene.has_node("PrologueReveal"), "black reveal covers apartment")
	check(not current_scene.player.is_processing(), "movement is blocked during reveal")
	check(await wait_for(func(): return current_scene != null and not current_scene.has_node("PrologueReveal")), "apartment reveal completes and frees itself")
	check(current_scene.player.is_processing(), "movement resumes after reveal")

	Engine.time_scale = 12.0
	intro = await _start_intro()
	var visited: Array[int] = []
	var dramatic_started := -1
	var final_started := -1
	var dramatic_ms := 0
	var final_ms := 0
	var title_seen := false
	var vibration_seen := false
	var deadline := Time.get_ticks_msec() + 20000
	while is_instance_valid(intro) and current_scene == intro and Time.get_ticks_msec() < deadline:
		if intro.line_label.visible and intro.line_index not in visited:
			visited.append(intro.line_index)
		if intro.line_index == 1 and not intro.line_label.visible and dramatic_started < 0:
			dramatic_started = Time.get_ticks_msec()
		if intro.line_index == 2 and intro.line_label.visible and dramatic_started >= 0 and dramatic_ms == 0:
			dramatic_ms = Time.get_ticks_msec() - dramatic_started
		if intro.line_index == 3 and not intro.line_label.visible and final_started < 0:
			final_started = Time.get_ticks_msec()
		if intro.title_card.visible and intro.title_card.modulate.a > 0.95:
			title_seen = intro.title_label.text == "O B S E S S I O N" and intro.chapter_label.text == "Глава I"
		if intro.title_card.visible and final_started >= 0 and final_ms == 0:
			final_ms = Time.get_ticks_msec() - final_started
		if intro.vibration.playing:
			vibration_seen = true
		await process_frame
	check(visited == [0, 1, 2, 3], "all blocks autoplay in order")
	check(dramatic_ms >= 150, "dramatic black pause after second block")
	check(final_ms >= 180, "black pause before title")
	check(title_seen, "spaced title and chapter appear")
	check(vibration_seen, "vibration plays at end of title")
	check(await wait_for(func(): return current_scene != null and current_scene.name == "Apartment", 20.0) and state.has_flag("intro_completed"), "automatic transition into apartment")
	check(await wait_for(func(): return current_scene != null and not current_scene.has_node("PrologueReveal")), "automatic reveal completes")
	Engine.time_scale = 1.0
	state.settings.reduced_motion = true
	intro = await _start_intro()
	await process_frame
	check(intro.line_label.modulate.a > 0.98, "reduced-motion setting disables fade")
	press_key(KEY_ESCAPE)
	check(await wait_for(func(): return current_scene != null and current_scene.name == "Apartment"), "reduced-motion skip works")
	check(not current_scene.has_node("PrologueReveal"), "reduced motion avoids reveal animation")
	print("PROLOGUE failures=", failures)
	quit(1 if failures else 0)
