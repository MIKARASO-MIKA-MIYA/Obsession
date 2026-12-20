extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _check(result: bool, message: String) -> void:
	print("PASS " if result else "FAIL ", message)
	if not result:
		failures += 1


func _run() -> void:
	create_timer(15.0).timeout.connect(func():
		_check(false, "localization test timed out")
		quit(1))
	var state := root.get_node("GameState")
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await scene_changed
	_check(current_scene.new_game_button.text == "Новая игра", "Russian is the default")

	var menu := current_scene
	menu.settings_button.pressed.emit()
	menu.settings_panel.language.item_selected.emit(1)
	await scene_changed
	_check(current_scene.new_game_button.text == "New Game", "English selection refreshes the menu")
	_check(StoryContent.read_dictionary("res://data/intro.json").chapter == "Chapter I", "prologue chapter translated")
	_check(StoryContent.read_dictionary("res://data/dialogues.json").conversations.rent.nodes.notice.speaker == "Notice",
		"story text translated while identifiers remain stable")

	state.begin_new_game()
	state.complete_intro()
	state.apartment_room = "kitchen"
	state.player_x = 365.0
	state.set_flag("rent_notice_read")
	change_scene_to_file("res://scenes/locations/apartment.tscn")
	await scene_changed
	var apartment := current_scene
	_check(apartment.room_label.text == "Kitchen", "room name is in English")
	apartment._show_phone()
	_check(apartment.phone.find_child("Tab_privacy", true, false).text == "Privacy", "phone apps are in English")
	apartment.phone.show_section("privacy")
	_check(apartment.phone.find_child("PrivacyRole2", true, false).text == "Observer", "privacy roles are in English")
	apartment.close_overlay()

	var site: Control = load("res://scripts/artist/computer_site.gd").new()
	apartment.add_child(site)
	site.show_route("detail/mountains")
	_check(site.find_child("AcceptOrder", true, false).text == "Accept commission", "commission actions are in English")
	_check(root.get_node("WalletAdapter").detail == "Set the path to the local RPC cookie.", "wallet status is in English")

	apartment._show_pause()
	apartment._show_settings()
	apartment.settings.language.item_selected.emit(0)
	await scene_changed
	_check(current_scene.room_label.text == "Кухня", "Russian selection refreshes the apartment")
	_check(state.has_flag("rent_notice_read") and state.apartment_room == "kitchen" and is_equal_approx(state.player_x, 365.0),
		"language change preserves current progress and position")
	state.update_setting("language", "en")
	TranslationServer.set_locale("ru")
	state.load_settings()
	_check(TranslationServer.get_locale() == "en", "English selection persists in the profile")
	print("LOCALIZATION failures=", failures)
	quit(0 if failures == 0 else 1)
