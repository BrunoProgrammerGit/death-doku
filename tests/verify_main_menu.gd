extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")
const MAIN_MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const CASE_LIBRARY_SCENE := "res://scenes/cases/CaseLibrary.tscn"


func _initialize() -> void:
	await _run()


func _run() -> void:
	var menu: Node = load(MAIN_MENU_SCENE).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame

	var buttons: Array = menu.get("main_buttons")
	var logo := menu.find_child("MenuLogo", true, false) as HBoxContainer
	var footer := menu.find_child("MenuFooter", true, false) as Label
	TestSupport.check(
		logo != null
			and (logo.get_child(1) as Label).get_theme_color("font_color") == Color("#FAF6EC")
			and footer != null
			and footer.get_theme_color("font_color") == Color("#FAF6EC").darkened(0.08),
		"main-menu logo and footer contrast with the dark investigation backdrop"
	)
	TestSupport.check(not buttons.is_empty(), "main menu creates its play button")
	if buttons.is_empty():
		quit(TestSupport.finish("verify_main_menu"))
		return

	var play_button := buttons[0] as Button
	TestSupport.check(
		play_button != null and play_button.pressed.is_connected(Callable(menu, "_start_game")),
		"play button is connected to its handler"
	)
	play_button.pressed.emit()
	for _frame in 30:
		if current_scene != null and current_scene.scene_file_path == CASE_LIBRARY_SCENE:
			break
		await process_frame

	var actual_scene_path := current_scene.scene_file_path if current_scene != null else "<null>"
	TestSupport.check(
		actual_scene_path == CASE_LIBRARY_SCENE,
		"play button opens the case library (actual scene: %s)" % actual_scene_path
	)
	if current_scene != null:
		current_scene.queue_free()
		await process_frame

	quit(TestSupport.finish("verify_main_menu"))
