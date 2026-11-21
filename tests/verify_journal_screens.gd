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
