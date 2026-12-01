extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")
const SCREEN_PATHS := [
	"res://scenes/user/Achievements.tscn",
	"res://scenes/user/Leaderboard.tscn",
	"res://scenes/user/History.tscn"
]
const MAIN_MENU_PATH := "res://scenes/main_menu/main_menu.tscn"


func _initialize() -> void:
	await _run()


func _run() -> void:
	for scene_path in SCREEN_PATHS:
		var screen := load(scene_path).instantiate() as Control
		root.add_child(screen)
		current_scene = screen
		await process_frame
		var buttons := screen.find_children("*", "Button", true, false)
		TestSupport.check(not buttons.is_empty(), "%s includes a back button" % scene_path)
		TestSupport.check(
			screen.get("_content") is VBoxContainer,
			"%s builds its paper content area" % scene_path
		)
		screen.queue_free()
		await process_frame

	var menu := load(MAIN_MENU_PATH).instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var navigation := menu.find_children("*", "GridContainer", true, false)
	TestSupport.check(navigation.is_empty(), "main menu has no oversized secondary navigation row")
	var menu_buttons := menu.find_children("*", "Button", true, false)
	var has_profile_records := false
	var has_language := false
	for button_value in menu_buttons:
		var button := button_value as Button
		has_profile_records = has_profile_records or button.text in [
			menu.tr("UI_TUTORIAL"),
			menu.tr("PROFILE_ACHIEVEMENTS"),
			menu.tr("MENU_LEADERBOARD"),
			menu.tr("MENU_HISTORY")
		]
		has_language = has_language or button.text in ["es", "en"]
	TestSupport.check(not has_profile_records, "tutorial and journal screens are not separate main-menu buttons")
	TestSupport.check(has_language, "main menu exposes the language selector")
	var profile := load("res://scenes/user/UserProfile.tscn").instantiate() as Control
	root.add_child(profile)
	current_scene = profile
	await process_frame
	var has_history_button := false
	for button_value in profile.find_children("*", "Button", true, false):
		var button := button_value as Button
		has_history_button = has_history_button or button.text == profile.tr("MENU_HISTORY")
	TestSupport.check(has_history_button, "profile contains the history entry")
	var history_screen := load("res://scenes/user/History.tscn").instantiate() as Control
	root.add_child(history_screen)
	current_scene = history_screen
	await process_frame
	TestSupport.check(
		history_screen.get("_content") is VBoxContainer,
		"history remains available as a profile journal screen"
	)
	var local_match := {
		"matchId": "match-1", "caseId": "case-1", "title": "Caso local",
		"mode": "classic", "result": "WON", "timeSeconds": 40, "timestamp": 1000
	}
	var remote_match := {
		"matchId": "match-1", "caseId": "case-1", "mode": "CLASSIC",
		"result": "WON", "timestamp": 995
	}
	var merged: Array = history_screen.call("_merge_history_entries", [local_match], [remote_match])
	TestSupport.check(
		merged.size() == 1 and merged[0].get("title") == "Caso local"
		and merged[0].get("timeSeconds") == 40,
		"local and remote copies of one match keep the title and time"
	)
	var legacy_match := local_match.duplicate()
	legacy_match.erase("matchId")
	merged = history_screen.call("_merge_history_entries", [legacy_match], [remote_match])
	TestSupport.check(
		merged.size() == 1 and merged[0].get("matchId") == "match-1",
		"legacy local match without an ID merges with its remote copy"
	)
	var later_match := remote_match.duplicate()
	later_match["timestamp"] = 970
	merged = history_screen.call("_merge_history_entries", [legacy_match], [later_match])
	TestSupport.check(merged.size() == 2, "separate legacy matches remain in history")
	legacy_match["mode"] = "tutorial"
	merged = history_screen.call("_merge_history_entries", [legacy_match], [remote_match])
	TestSupport.check(merged.size() == 2, "tutorial and classic matches remain distinct")
	TestSupport.check(
		history_screen.call("_localized_mode", "tutorial") == history_screen.tr("UI_TUTORIAL"),
		"tutorial history is labeled as tutorial"
	)
	history_screen.call("_on_case_library_loaded", [{"id": "case-remote", "title": "Caso remoto"}])
	history_screen.set("_remote_history", [{
		"matchId": "remote-1", "caseId": "case-remote", "mode": "CLASSIC",
		"result": "WON", "timeSeconds": 42, "timestamp": 1000
	}])
	history_screen.call("_render_history")
	var history_texts: Array[String] = []
	TestSupport.collect_texts(history_screen.get("_content"), history_texts)
	TestSupport.check(
		history_texts.has("Caso remoto") and history_texts.has("00:00:42"),
		"remote history shows the case title and elapsed time"
	)
	history_screen.call("_return_to_menu")
	for _frame in 30:
		if current_scene != null and current_scene.scene_file_path == "res://scenes/user/UserProfile.tscn":
			break
		await process_frame
	TestSupport.check(
		current_scene != null and current_scene.scene_file_path == "res://scenes/user/UserProfile.tscn",
		"history returns to the profile"
	)
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	quit(TestSupport.finish("verify_journal_screens"))
