extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")
const SCREEN_PATHS := [
	"res://scenes/user/Achievements.tscn",
	"res://scenes/user/Leaderboard.tscn",
	"res://scenes/user/History.tscn"
]
const MAIN_MENU_PATH := "res://scenes/main_menu/main_menu.tscn"
const GAME_BOARD_PATH := "res://scenes/board/GameBoard.tscn"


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
	TestSupport.check(not navigation.is_empty(), "main menu exposes a compact navigation row")
	var menu_buttons := menu.find_children("*", "Button", true, false)
	var has_tutorial := false
	var has_language := false
	for button_value in menu_buttons:
		var button := button_value as Button
		has_tutorial = has_tutorial or button.text == menu.tr("UI_TUTORIAL")
		has_language = has_language or button.text.contains("IDIOMA") or button.text.contains("LANGUAGE")
	TestSupport.check(has_tutorial, "main menu exposes direct tutorial access")
	TestSupport.check(has_language, "main menu exposes the language selector")
	menu.call("_start_tutorial")
	for _frame in 180:
		if current_scene != null and current_scene.scene_file_path == GAME_BOARD_PATH:
			break
		await process_frame
	var board := current_scene
	TestSupport.check(
		board != null and board.scene_file_path == GAME_BOARD_PATH,
		"tutorial opens the game board directly"
	)
	if board != null and board.scene_file_path == GAME_BOARD_PATH:
		TestSupport.check(
			bool(board.get("is_tutorial_mode")),
			"direct tutorial launch sets is_tutorial_mode"
		)
		TestSupport.check(
			bool(board.get("_tutorial_pending")),
			"direct tutorial launch queues the guided overlay"
		)
		board.call("_start_tutorial_if_pending")
		await process_frame
		TestSupport.check(
			board.get_node_or_null("TutorialOverlay") != null,
			"direct tutorial launch activates guided messages"
		)
		board.queue_free()
		await process_frame
	quit(TestSupport.finish("verify_journal_screens"))
