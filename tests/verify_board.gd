extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")
const PositionState = preload("res://scenes/board/BoardPositionState.gd")
const BoardCellGridOverlay = preload("res://scenes/board/BoardCellGridOverlay.gd")
const VISUAL_CATALOG = preload("res://data/case_visual_catalog.gd")
const OfflineDemoCase = preload("res://data/OfflineDemoCase.gd")

var _api: Node
var _board: Node


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	_api.set("selected_mode", "classic")
	_api.set("selected_case", {})
	_board = load("res://scenes/board/GameBoard.tscn").instantiate()
	root.add_child(_board)
	await process_frame
	await process_frame
	_test_saga_panel()
	_test_position_state()
	_test_updated_visual_assets()
	await _test_case_folder_transition()
	await _test_offline_demo_case_fallback()
	await _test_tutorial_validation()
	await _test_board_dimensions()
	await _test_room_specific_floors()
	await _test_case_visuals_and_interaction()
	await _test_object_legend_deduplication()
	await _test_erase_mode()
	await _test_case_reset()
	await _test_versus_server_assignment()
	_test_timed_countdown_and_expiry()
	var exit_code := TestSupport.finish("verify_board")
	_board.queue_free()
	await process_frame
	quit(exit_code)


func _test_saga_panel() -> void:
	var panel := _board.get("_saga_panel") as PanelContainer
	var button := _board.get("_saga_button") as Button
	TestSupport.check(
		is_instance_valid(panel) and not panel.visible and is_instance_valid(button),
		"board exposes a hidden, accessible pixel-art saga panel"
	)
	_board.call("_toggle_saga_panel")
	TestSupport.check(panel.visible, "saga panel toggles open from its header button")
	_board.call("_set_saga_steps", "COMPLETED", "COMPENSATED", "COMPENSATED")
	var rows: Array = _board.get("_saga_step_labels")
	TestSupport.check(
		rows.size() == 3
		and rows[1].text.contains(tr("BOARD_SAGA_STATUS_COMPENSATED"))
		and rows[2].get_theme_color("font_color") == Color("#7A6855"),
		"saga panel shows compensated steps with a distinct audit status"
	)
	_board.call("_set_validation_pending", true)
	var validate_button := _board.get("_validate_button") as Button
	TestSupport.check(
		validate_button.disabled and validate_button.text == tr("BOARD_VALIDATING"),
		"validation disables and relabels the submit button while pending"
	)
	_board.call("_set_validation_pending", false)


func _test_position_state() -> void:
	var state = PositionState.new()
	state.configure("state-a", 2, 3, {"0:0": true, "1:0": true, "2:1": true})
	TestSupport.check(state.place("character-a", 0, 0), "state accepts an occupiable in-bounds cell")
	TestSupport.check(not state.place("character-b", 0, 0), "state rejects a second character in one cell")
	TestSupport.check(not state.place("character-b", 2, 0), "state rejects a blocked cell")
	TestSupport.check(not state.place("character-b", 3, 0), "state rejects an out-of-bounds cell")
	TestSupport.check(state.place("character-a", 1, 0), "state moves an existing character")
	TestSupport.check(state.character_at(0, 0).is_empty(), "moving clears the previous coordinate")
	var payload: Dictionary = state.export_payload()
	var exported: Array = payload.get("positions", [])
	TestSupport.check(
		exported.size() == 1 and exported[0] == {"characterId": "character-a", "x": 1, "y": 0},
		"state exports zero-based validation positions"
	)
	TestSupport.check(state.remove_at(1, 0) == "character-a", "state removes a character by cell")
	state.place("character-a", 2, 1)
	state.configure("state-a", 2, 3, {"0:0": true, "1:0": true, "2:1": true})
	TestSupport.check(state.character_at(2, 1) == "character-a", "same-case configuration preserves positions")
	state.configure("state-b", 2, 3, {"0:0": true})
	TestSupport.check(state.export_payload().get("positions", []).is_empty(), "different case resets positions")


func _test_updated_visual_assets() -> void:
	var asset_ids := [
		"obstacle.carpet", "obstacle.carpet.double", "obstacle.bush", "obstacle.box",
		"obstacle.car", "obstacle.car.double", "obstacle.bookcase", "obstacle.statue",
		"obstacle.table", "obstacle.table.double", "obstacle.plant", "obstacle.armchair",
		"obstacle.television", "character.man.hombre1", "character.man.hombre2",
		"character.man.hombre3", "character.man.hombre4", "character.man.hombre5",
		"character.woman.mujer1", "character.woman.mujer2", "character.woman.mujer3",
		"character.woman.mujer4", "character.woman.mujer5"
	]
	for asset_id: String in asset_ids:
		TestSupport.check(
			VISUAL_CATALOG.texture_for(asset_id) != null,
			"backend visual ID %s resolves to an imported texture" % asset_id
		)


func _test_case_folder_transition() -> void:
	var dto := _make_case("folder-case", 3, 3)
	_board.set("case_data", {"id": dto["id"], "title": dto["title"]})
	_board.call("_show_case_folder_cover")
	var overlay := _board.get("_folder_transition_overlay") as Control
	TestSupport.check(is_instance_valid(overlay) and overlay.visible, "selected case shows a forensic folder cover")
	TestSupport.check(
		(_board.get("_folder_transition_title") as Label).text == dto["title"],
		"folder pages identify the selected case"
	)
	TestSupport.check(
		(_board.get("_folder_transition_cover_title") as Label).text == dto["title"],
		"folder cover is labeled with the selected case"
	)
	await _show_case(dto)
	for _frame in 180:
		if _board.get("_folder_transition_overlay") == null:
			break
		await process_frame
	TestSupport.check(
		_board.get("_folder_transition_overlay") == null,
		"successful case load animates the folder open and reveals the board"
	)
func _test_offline_demo_case_fallback() -> void:
	var demo_summary := OfflineDemoCase.load_summary()
	var demo_document := OfflineDemoCase.load_document()
	TestSupport.check(
		demo_summary.get("id") == OfflineDemoCase.CASE_ID,
		"offline demo summary loads from its JSON document"
	)
	var was_offline := bool(_api.get("offline_mode"))
	_api.set("offline_mode", true)
	_board.set("case_data", demo_summary)
	_board.set("_rendered_case_id", "")
	_board.call("_on_api_error", 503, "HTTP_503")
	TestSupport.check(
		_board.get("_rendered_case_id").is_empty(),
		"server errors do not replace backend case responses with the local demo"
	)
	_board.call("_on_api_error", 0, "CONNECTION_ERROR")
	await process_frame
	TestSupport.check(
		_board.get("_rendered_case_id") == OfflineDemoCase.CASE_ID,
		"connection failure selects the local demo case"
	)
	TestSupport.check(
		(_board.get("_grid") as GridContainer).get_child_count() == 25,
		"connection failure loads every cell from the local demo document"
	)
	await process_frame
	await process_frame
	TestSupport.check(
		(_board.get("_status") as Label).text == _board.tr("OFFLINE_DEMO_STATUS"),
		"local training case is clearly marked as a tutorial"
	)
	for _frame in 180:
		if _board.get_node_or_null("TutorialOverlay") != null:
			break
		await process_frame
	var tutorial := _board.get_node_or_null("TutorialOverlay") as CanvasLayer
	TestSupport.check(
		tutorial != null
		and int(tutorial.get("layer")) == 100
		and (_board.get("_tutorial_overlay") as CanvasLayer) == tutorial,
		"offline demo opens its tutorial in a top-level canvas layer"
	)
	if tutorial != null:
		var tutorial_step := tutorial.get("_step_label") as Label
		TestSupport.check(
			tutorial_step != null
			and tutorial_step.text == (_board.tr("TUTORIAL_STEP") + " 1/7"),
			"tutorial begins at the first of seven steps"
		)
		var tutorial_buttons := _button_texts(tutorial)
		TestSupport.check(
			tutorial_buttons.has(_board.tr("TUTORIAL_SKIP"))
			and tutorial_buttons.has(_board.tr("TUTORIAL_NEXT")),
			"tutorial provides skip and next actions"
		)
		var tutorial_next := tutorial.get("_next_button") as Button
		var tutorial_next_style := tutorial_next.get_theme_stylebox("normal") as StyleBoxFlat
		TestSupport.check(
			tutorial_next.get_theme_color("font_color") == Color("#1E1815")
			and tutorial_next_style.bg_color == Color("#F7F1E3")
			and (tutorial.get("_message_label") as Label).get_theme_font_size("font_size") >= 14,
			"tutorial actions and copy keep readable pixel-paper contrast"
		)
		for _step in 6:
			tutorial.call("_advance")
		TestSupport.check(
			(tutorial.get("_step_label") as Label).text == (_board.tr("TUTORIAL_STEP") + " 7/7")
			and (tutorial.get("_next_button") as Button).text == _board.tr("TUTORIAL_FINISH"),
			"last tutorial step offers the finish action"
		)
		tutorial.call("_advance")
		await process_frame
		TestSupport.check(
			_board.get("_tutorial_overlay") == null,
			"finishing the tutorial leaves the offline case open for free play"
		)
	var tutorial_button: Button
	for button: Button in _buttons(_board):
		if button.text == _board.tr("UI_TUTORIAL"):
			tutorial_button = button
			break
	if tutorial_button != null:
		tutorial_button.pressed.emit()
		await process_frame
	TestSupport.check(
		tutorial_button != null
		and _board.get_node_or_null("TutorialOverlay") != null,
		"game-board Tutorial button reopens the guided interface"
	)
	var reopened_tutorial := _board.get_node_or_null("TutorialOverlay") as CanvasLayer
	if reopened_tutorial != null:
		var skip_tutorial: Button
		for button: Button in _buttons(reopened_tutorial):
			if button.text == _board.tr("TUTORIAL_SKIP"):
				skip_tutorial = button
				break
		if skip_tutorial != null:
			skip_tutorial.pressed.emit()
			await process_frame
	TestSupport.check(
		_board.get("_tutorial_overlay") == null,
		"skipping the reopened tutorial returns to the game board"
	)
	var demo_characters := _board.get("_characters") as GridContainer
	TestSupport.check(
		demo_characters.get_child_count() == (demo_document.get("characters", []) as Array).size(),
		"local demo renders all suspect and victim character cards"
	)
	var demo_character := demo_characters.get_child(0) as DeathDokuCharacterCard
	TestSupport.check(
		demo_character.portrait.visible and demo_character.portrait.texture != null,
		"local demo character card shows its portrait"
	)
	var card_style := demo_character.get_theme_stylebox("normal") as StyleBoxFlat
	TestSupport.check(
		card_style.bg_color == Color("#FAF6EC")
		and card_style.border_color == Color("#8C7A65")
		and card_style.border_width_left == 1
		and card_style.shadow_offset == Vector2(2, 2)
		and not card_style.anti_aliasing
		and demo_character.portrait.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and demo_character.custom_minimum_size.y >= 166.0
		and not demo_character.clue_label.has_theme_stylebox_override("normal"),
		"character portrait, role and clue share one compact cream Polaroid card"
	)
	TestSupport.check(
		demo_character.clue_panel is MarginContainer
		and demo_character.victim_note_panel is MarginContainer,
		"character clues and victim note share the card without nested frames"
	)
	var clue_panel_rect := demo_character.clue_panel.get_global_rect()
	var card_rect := demo_character.get_global_rect()
	TestSupport.check(
		clue_panel_rect.position.y >= card_rect.position.y
		and clue_panel_rect.end.y <= card_rect.end.y
		and demo_character.clue_label.get_combined_minimum_size().y <= demo_character.clue_label.size.y + 1.0,
		"character clue text stays within the single card frame"
	)
	var demo_clue_text := ""
	for clue: Dictionary in demo_document.get("clues", []):
		if clue.get("characterId") == demo_character.character_data.get("id"):
			demo_clue_text = str(clue.get("text", ""))
			break
	TestSupport.check(
		(demo_character.get_node("Margin/Content/Clue/Label") as Label).text == demo_clue_text,
		"local demo clue appears on its associated character card"
	)
	var victim_card: DeathDokuCharacterCard
	for character_card: Node in demo_characters.get_children():
		if str((character_card as DeathDokuCharacterCard).character_data.get("role", "")).to_upper() == "VICTIM":
			victim_card = character_card as DeathDokuCharacterCard
			break
	var victim_data: Dictionary = victim_card.get("character_data")
	TestSupport.check(
		victim_data.get("name") == "Valeria"
		and victim_data.get("role") == "VICTIM"
		and victim_data.get("is_victim") == true,
		"local demo includes Valeria as a named victim character"
	)
	TestSupport.check(
		not victim_card.clue_panel.visible
		and victim_card.victim_note_panel.visible
		and victim_card.victim_mark.visible
		and victim_card.role_label.visible
		and victim_card.role_label.text == _board.tr("CHARACTER_VICTIM")
		and victim_card.victim_note_label.text == "La Víctima. Ocupa la última posición libre.",
		"victim card shows its role, X and placement note without a clue panel"
	)
	var victim_cell := _cell_at(1, 0) as DeathDokuBoardCell
	var victim_id := str(victim_data.get("id", ""))
	var victim_drag := {"kind": "character", "character": victim_data, "portrait": victim_card.portrait.texture}
	TestSupport.check(
		bool(victim_cell.call("_can_drop_data", Vector2.ZERO, victim_drag)),
		"victim card can be dragged onto an occupiable cell"
	)
	victim_cell.call("_drop_data", Vector2.ZERO, victim_drag)
	TestSupport.check(
		victim_cell.character_id == victim_id
		and _board.get("positions").size() == 1,
		"placing the victim records her as a real character position"
	)
	var demo_overlay := _board.get("_map_overlay_layer") as Control
	var library_label := demo_overlay.get_node_or_null("RoomLabel_reading-room") as Label
	var archive_label := demo_overlay.get_node_or_null("RoomLabel_archive-room") as Label
	var study_label := demo_overlay.get_node_or_null("RoomLabel_study-room") as Label
	TestSupport.check(
		library_label != null and library_label.text == "BIBLIOTECA"
		and archive_label != null and archive_label.text == "ARCHIVO"
		and study_label != null and study_label.text == "SALA DE ESTUDIO",
		"all room names are rendered as compact map overlays"
	)
	var room_label_style: StyleBoxFlat
	if library_label != null:
		room_label_style = library_label.get_theme_stylebox("normal") as StyleBoxFlat
	TestSupport.check(
		room_label_style != null
		and room_label_style.bg_color == Color.WHITE
		and room_label_style.border_width_left == 1
		and not room_label_style.anti_aliasing
		and library_label.size.x < demo_overlay.size.x * 0.75,
		"room name uses a compact white pixel-art pill rather than a full-width bar"
	)
	var shelf_cell := _cell_at(0, 0) as DeathDokuBoardCell
	var library_color := (shelf_cell.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var adjacent_library_color := (
		(_cell_at(1, 0).get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	)
	var archive_color := (
		(_cell_at(3, 0).get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	)
	TestSupport.check(
		shelf_cell.get("_room_label").is_empty()
		and (shelf_cell.get("_floor_texture") as TextureRect).texture != null
		and is_equal_approx((shelf_cell.get("_floor_texture") as TextureRect).modulate.a, 0.78),
		"demo floor texture stays visible over its pastel room tile"
	)
	TestSupport.check(
		library_color != adjacent_library_color and library_color != archive_color,
		"room colors are distinct and alternate between neighboring floor tiles"
	)
	var pixel_theme := _board.theme as Theme
	var back_button: Button
	for button: Button in _buttons(_board):
		if button.text == _board.tr("UI_BACK"):
			back_button = button
			break
	TestSupport.check(
		pixel_theme != null
		and pixel_theme.default_font != null
		and pixel_theme.default_font.resource_path == "res://assets/fonts/PixelifySans.ttf"
		and pixel_theme.default_font_size == 16,
		"board uses the readable pixel font with a legible default size"
	)
	TestSupport.check(
		back_button != null
		and back_button.custom_minimum_size == Vector2(92, 34)
		and back_button.get_theme_stylebox("normal") is StyleBoxFlat
		and (back_button.get_theme_stylebox("normal") as StyleBoxFlat).bg_color == Color("#F7F1E3")
		and not (back_button.get_theme_stylebox("normal") as StyleBoxFlat).anti_aliasing,
		"header button keeps compact dimensions and crisp high-contrast pixel styling"
	)
	var table_overlay := demo_overlay.get_node_or_null("MultiCellObject_demo-desk") as TextureRect
	TestSupport.check(
		table_overlay != null
		and table_overlay.texture != null
		and table_overlay.size.x >= shelf_cell.size.x * 1.8,
		"double table is drawn once across both occupied map cells"
	)
	_api.set("offline_mode", false)
	_board.set("_rendered_case_id", "")
	_board.call("_on_api_error", 401, "UNAUTHORIZED")
	await process_frame
	TestSupport.check(
		(_board.get("_grid") as GridContainer).get_child_count() == 25
		and (_board.get("_status") as Label).text == _board.tr("ERROR_SESSION_EXPIRED"),
		"expired session still opens the local demo and surfaces the auth warning"
	)
	_api.set("offline_mode", was_offline)


func _test_tutorial_validation() -> void:
	var demo := OfflineDemoCase.load_document()
	demo["offlineDemo"] = true
	demo["localTutorial"] = true
	var was_offline := bool(_api.get("offline_mode"))
	var previous_mode := str(_api.get("selected_mode"))
	_api.set("offline_mode", false)
	_api.set("selected_mode", "classic")
	_api.set("selected_case", demo)
	await TestSupport.reset(self)
	var old_positions := _board.get("_position_state") as RefCounted
	old_positions.call("configure", "before-tutorial-validation", 5, 5, {})
	_board.set("_rendered_case_id", "")
	await _show_case(demo)

	var solution: Dictionary = demo.get("solution", {})
	var expected: Array = solution.get("positions", [])
	for index in range(expected.size() - 1):
		var position: Dictionary = expected[index]
		var character: Dictionary = _board.call(
			"_character_by_id", str(position.get("characterId", ""))
		)
		var cell := _cell_at(int(position["x"]), int(position["y"])) as DeathDokuBoardCell
		TestSupport.check(
			_board.call("assign_character", cell, character),
			"tutorial solution accepts the correct position for %s" % character.get("name", "")
		)
	_board.call("_validate_solution")
	var correct_checks := 0
	for index in range(expected.size() - 1):
		var position: Dictionary = expected[index]
		var cell := _cell_at(int(position["x"]), int(position["y"])) as DeathDokuBoardCell
		if bool((cell.get("_tutorial_check_label") as Label).visible):
			correct_checks += 1
	TestSupport.check(
		(_board.get("_status") as Label).text
		== (_board.tr("BOARD_TUTORIAL_PROGRESS") % [expected.size() - 1, expected.size()])
		and correct_checks == expected.size() - 1,
		"tutorial validation displays progressive checks without requiring backend validation"
	)

	var last_position: Dictionary = expected[expected.size() - 1]
	var last_character: Dictionary = _board.call(
		"_character_by_id", str(last_position.get("characterId", ""))
	)
	var last_cell := _cell_at(int(last_position["x"]), int(last_position["y"])) as DeathDokuBoardCell
	TestSupport.check(
		_board.call("assign_character", last_cell, last_character),
		"tutorial accepts the final character in its solution cell"
	)
	_board.call("_validate_solution")
	var completion_dialog := _board.get("_tutorial_result_dialog") as Window
	var result_texts := _texts([completion_dialog]) if completion_dialog != null else []
	var state: Dictionary = await TestSupport.stub_state(self)
	var requests: Array = state.get("requests", [])
	var sent_validation_request := false
	for request: Dictionary in requests:
		var path := str(request.get("path", ""))
		if path.contains("validate") or path.contains("attempt") or path.contains("solution"):
			sent_validation_request = true
	TestSupport.check(
		bool(_board.get("_tutorial_completed"))
		and bool((_board.get("case_data") as Dictionary).get("tutorialCompleted", false))
		and completion_dialog != null
		and result_texts.has("Diego")
		and result_texts.has("Valeria")
		and _count_texture_rects(completion_dialog) == 2
		and not sent_validation_request,
		"solved tutorial reveals culprit and victim portraits locally and marks the tutorial complete"
	)
	if completion_dialog != null:
		completion_dialog.queue_free()
	_board.set("_tutorial_result_dialog", null)
	_board.set("_result_open", false)
	_api.set("offline_mode", was_offline)
	_api.set("selected_mode", previous_mode)


func _test_board_dimensions() -> void:
	var layout := _board.get("_board_layout") as GridContainer
	var side_content := (_board.get("_side_panel") as PanelContainer).get_child(0) as VBoxContainer
	var clues_title_index := -1
	var characters_title_index := -1
	for index in side_content.get_child_count():
		var child := side_content.get_child(index) as HBoxContainer
		if child == null or child.get_child_count() < 2:
			continue
		var title := child.get_child(1) as Label
		if title == null:
			continue
		if title.text == _board.tr("BOARD_CLUES"):
			clues_title_index = index
		elif title.text == _board.tr("BOARD_CHARACTERS"):
			characters_title_index = index
	TestSupport.check(
		clues_title_index >= 0 and clues_title_index < characters_title_index,
		"general clues appear above the character cards"
	)
	var compact: bool = _board.get_viewport_rect().size.x < 900
	var button_texts := _button_texts(_board)
	TestSupport.check(
		layout != null
		and layout.columns == (1 if compact else 2)
		and layout.get_child(0) == (_board.get("_board_panel") if compact else _board.get("_side_panel")),
		"fixed layout keeps the evidence panel left of the map without a draggable splitter"
	)
	TestSupport.check(
		not button_texts.has("+") and not button_texts.has("−") and not button_texts.has("↺")
		and not _texts([_board]).has("100%"),
		"manual map zoom controls are removed while automatic sizing remains"
	)
	var mark_toggle := _board.get("_mark_toggle") as Button
	var draft_toggle := _board.get("_draft_toggle") as Button
	var erase_toggle := _board.get("_erase_toggle") as Button
	var auto_x_toggle := _board.get("_auto_x_toggle") as Button
	TestSupport.check(
		mark_toggle != null
		and draft_toggle != null
		and erase_toggle != null
		and auto_x_toggle != null
		and mark_toggle.tooltip_text == "Marcar / quitar X de descarte"
		and draft_toggle.tooltip_text == "Modo Borrador (notas tentativas)"
		and erase_toggle.tooltip_text == "Borrar personaje o X de una celda"
		and auto_x_toggle.tooltip_text == _board.tr("BOARD_AUTO_X_TOOLTIP")
		and mark_toggle.custom_minimum_size == Vector2(36, 36)
		and draft_toggle.custom_minimum_size == Vector2(36, 36)
		and erase_toggle.custom_minimum_size == Vector2(36, 36)
		and auto_x_toggle.custom_minimum_size == Vector2(36, 36)
		and mark_toggle.size_flags_horizontal == Control.SIZE_SHRINK_END
		and mark_toggle.size_flags_vertical == Control.SIZE_SHRINK_CENTER
		and mark_toggle.alignment == HORIZONTAL_ALIGNMENT_CENTER
		and erase_toggle.alignment == HORIZONTAL_ALIGNMENT_CENTER
		and draft_toggle.alignment == HORIZONTAL_ALIGNMENT_CENTER
		and auto_x_toggle.alignment == HORIZONTAL_ALIGNMENT_CENTER
		and mark_toggle.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and erase_toggle.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and draft_toggle.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and auto_x_toggle.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and mark_toggle.icon is ImageTexture
		and draft_toggle.icon is ImageTexture
		and erase_toggle.icon is ImageTexture
		and auto_x_toggle.icon is ImageTexture
		and not (mark_toggle is CheckButton)
		and not (draft_toggle is CheckButton),
		"board tools are square icon buttons with generated pixel icons and descriptive tooltips"
	)
	var validate_button: Button
	for button: Button in _buttons(_board):
		if button.text == _board.tr("BOARD_VALIDATE"):
			validate_button = button
			break
	var toggle_pressed_style := mark_toggle.get_theme_stylebox("pressed") as StyleBoxFlat
	var toggle_normal_style := mark_toggle.get_theme_stylebox("normal") as StyleBoxFlat
	var primary_normal_style := validate_button.get_theme_stylebox("normal") as StyleBoxFlat
	TestSupport.check(
		toggle_pressed_style.bg_color == Color("#E8B858")
		and toggle_pressed_style.border_color == Color("#1E1815")
		and toggle_pressed_style.border_width_left == 3
		and not toggle_pressed_style.anti_aliasing
		and toggle_pressed_style.corner_radius_top_left == 0,
		"selected tools use a warm amber fill and a crisp three-pixel ink border"
	)
	TestSupport.check(
		toggle_pressed_style.content_margin_top == toggle_normal_style.content_margin_top + 1.0
		and toggle_pressed_style.shadow_offset == Vector2(3, 3)
		and toggle_pressed_style.shadow_size == 1
		and not toggle_normal_style.anti_aliasing,
		"selected tools sink by one pixel with a hard drop shadow"
	)
	TestSupport.check(
		validate_button != null
		and validate_button.get_theme_color("font_color") == Color("#FFFDF7")
		and primary_normal_style.bg_color == Color("#3D6B4F")
		and primary_normal_style.border_color == Color("#1E2E24"),
		"Validate deduction is a high-contrast forest-green primary action"
	)
	var line_edit_style := _board.theme.get_stylebox("normal", "LineEdit") as StyleBoxFlat
	TestSupport.check(
		line_edit_style.bg_color == Color("#FFFDF9")
		and line_edit_style.border_color == Color("#2B211B")
		and not line_edit_style.anti_aliasing
		and line_edit_style.corner_radius_top_left == 0
		and _board.theme.get_color("font_placeholder_color", "LineEdit") == Color("#6E6259"),
		"shared LineEdit theme uses legible placeholder text on crisp bone-white fields"
	)
	mark_toggle.button_pressed = true
	draft_toggle.button_pressed = true
	TestSupport.check(
		bool(_board.get("draft_mode"))
		and not bool(_board.get("mark_mode"))
		and not mark_toggle.button_pressed,
		"toolbar signal connections enforce mutual exclusion between X and draft modes"
	)
	erase_toggle.button_pressed = true
	TestSupport.check(
		bool(_board.get("erase_mode"))
		and not bool(_board.get("mark_mode"))
		and not bool(_board.get("draft_mode")),
		"erase mode is mutually exclusive with X and draft modes"
	)
	draft_toggle.button_pressed = false
	erase_toggle.button_pressed = false
	auto_x_toggle.button_pressed = true
	TestSupport.check(bool(_board.get("auto_x_mode")), "Auto-X toggle updates its board behavior state")
	auto_x_toggle.button_pressed = false
	var compact_buttons := true
	for button: Button in _buttons(_board):
		if button is DeathDokuCharacterCard:
			continue
		if button.name.ends_with("ToolButton"):
			if button.custom_minimum_size != Vector2(36, 36):
				compact_buttons = false
			continue
		if (
			button.custom_minimum_size.x > 140.0
			or button.custom_minimum_size.y > 34.0
			or button.size_flags_horizontal == Control.SIZE_EXPAND_FILL
		):
			compact_buttons = false
	TestSupport.check(compact_buttons, "action buttons remain compact and do not stretch across panels")
	var case_content := (_board.get("_side_panel") as PanelContainer).get_child(0) as VBoxContainer
	var case_header := case_content.get_child(0) as HBoxContainer
	var case_title_label := case_header.get_child(0) as Label
	var side_panel_style := (_board.get("_side_panel") as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	var board_header := (
		(_board.get("_board_panel") as PanelContainer).get_child(0).get_child(0).get_child(0)
		as HBoxContainer
	)
	var header_spacer := board_header.get_child(0) as Control
	var tool_row := board_header.get_child(1) as HBoxContainer
	var side_texts := _texts([case_content])
	var occupiable_scroll := (_board.get("_occupiable_legend") as HFlowContainer).get_parent() as ScrollContainer
	var blocked_scroll := (_board.get("_non_occupiable_legend") as HFlowContainer).get_parent() as ScrollContainer
	var solid_background := _board.get_child(0) as ColorRect
	TestSupport.check(
		solid_background.color == Color("#DCD6C8")
		and side_panel_style.bg_color == Color("#EFE5CE")
		and side_panel_style.shadow_offset == Vector2(3, 3)
		and not side_panel_style.anti_aliasing
		and not case_title_label.text.is_empty()
		and side_texts.count(_board.tr("BOARD_CHARACTERS")) == 1
		and side_texts.count(_board.tr("BOARD_CLUES")) == 1
		and not side_texts.has("EXPEDIENTE")
		and not side_texts.has(_board.tr("BOARD_CASE_FILE"))
		and (_board.get("_folder_case_metadata") as Label).text.contains("×")
		and header_spacer.size_flags_horizontal == Control.SIZE_EXPAND_FILL
		and tool_row.size_flags_vertical == Control.SIZE_SHRINK_CENTER
		and tool_row.get_child(0).name == "xToolButton"
		and tool_row.get_child(1).name == "eraserToolButton"
		and tool_row.get_child(2).name == "draftToolButton"
		and tool_row.get_child(3).name == "x_plusToolButton"
		and case_content.get_theme_constant("separation") == 4
		and occupiable_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED
		and blocked_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"case header, evidence sections, right-aligned compact tools and wrapping legend match the board layout"
	)
	for dimensions: Vector2i in [Vector2i(3, 3), Vector2i(9, 9), Vector2i(6, 8)]:
		var dto := _make_case("dimensions-%d-%d" % [dimensions.x, dimensions.y], dimensions.x, dimensions.y)
		await _show_case(dto)
		var grid := _board.get("_grid") as GridContainer
		TestSupport.check(grid.columns == dimensions.y, "%dx%d board sets its column count" % [dimensions.x, dimensions.y])
		TestSupport.check(grid.get_child_count() == dimensions.x * dimensions.y, "%dx%d board renders every cell" % [dimensions.x, dimensions.y])
		TestSupport.check(
			is_equal_approx((_board.get("_board_aspect") as AspectRatioContainer).ratio, float(dimensions.y) / float(dimensions.x)),
			"%dx%d board keeps its rectangular aspect ratio" % [dimensions.x, dimensions.y]
		)
		TestSupport.check(
			grid.get_theme_constant("h_separation") == 0
			and grid.get_theme_constant("v_separation") == 0,
			"board cells touch without gaps"
		)


func _test_room_specific_floors() -> void:
	var dto := _make_case("room-specific-floors", 2, 2)
	dto["visuals"] = {"floorId": "floor.marble.center"}
	dto["rooms"] = [
		{"id": "room-wood", "name": "Galería", "floorId": "floor.wood.center"},
		{"id": "room-stone", "name": "Taller", "floorId": "floor.stone.center"}
	]
	for cell: Dictionary in dto["cells"]:
		cell["roomId"] = "room-wood" if int(cell["y"]) == 0 else "room-stone"
		# Simulate the API mapper filling the case-wide fallback on every cell.
		cell["visual"] = {"floorId": "floor.marble.center"}
	dto["cells"][0]["visual"] = {"floorId": "floor.carpet.red"}
	await _show_case(dto)
	var wood_visual: Dictionary = _cell_at(1, 0).get("_visual")
	var stone_visual: Dictionary = _cell_at(1, 1).get("_visual")
	var custom_visual: Dictionary = _cell_at(0, 0).get("_visual")
	TestSupport.check(
		wood_visual.get("floorId") == "floor.wood.center"
		and stone_visual.get("floorId") == "floor.stone.center",
		"room-specific floors override the case-wide floor returned by the API"
	)
	TestSupport.check(
		custom_visual.get("floorId") == "floor.carpet.red",
		"an explicit per-cell floor remains higher priority than its room floor"
	)


func _test_case_visuals_and_interaction() -> void:
	var dto := _make_case("visual-case", 3, 3)
	var cell_values: Array = dto["cells"]
	for cell: Dictionary in cell_values:
		var x := int(cell["x"])
		var y := int(cell["y"])
		if (x == 0 and y == 0) or (x == 1 and y == 0) or (x == 0 and y == 1):
			cell["roomId"] = "irregular-room"
			cell["name"] = "Sala irregular"
		else:
			cell["roomId"] = "room-%d-%d" % [x, y]
			cell["name"] = "Habitacion %d-%d" % [x, y]
		if (x == 1 and y == 1) or (x == 2 and y == 1) or (x == 2 and y == 2):
			cell["occupable"] = false
		if x == 0 and y == 0:
			cell["visual"] = {"floorId": "missing.floor", "obstacleId": "missing.obstacle"}
	dto["objects"] = [
		{"id": "chair-single", "type": "CHAIR", "name": "Silla", "cells": [{"x": 0, "y": 0}]},
		{"id": "table-wide", "type": "TABLE", "name": "Mesa", "visualId": "obstacle.table.double", "cells": [{"x": 1, "y": 1}, {"x": 2, "y": 1}]}
	]
	dto["walls"] = [
		{"x": 0, "y": 0, "side": "EAST"},
		{"x": 1, "y": 0, "side": "WEST"},
		{"x": 0, "y": 1, "side": "SOUTH"}
	]
	dto["clues"] = [
		{"id": "general", "text": "Pista general", "scope": "GENERAL"},
		{"id": "personal-a", "text": "Pista de Elena", "scope": "CHARACTER", "characterId": "person-a"},
		{"id": "legacy", "text": "Pista antigua"}
	]
	dto["characters"] = [
		{"id": "person-a", "name": "Elena", "role": "SUSPECT", "visualId": "missing.character"},
		{"id": "person-b", "name": "Mario", "role": "SUSPECT"}
	]
	await _show_case(dto)
	await process_frame
	var cells: Array = _board.get("cells")
	var cell00: Node = _cell_at(0, 0)
	var cell10: Node = _cell_at(1, 0)
	var cell11: Node = _cell_at(1, 1)
	var cell21: Node = _cell_at(2, 1)
	TestSupport.check(cell00.get("room_id") == "irregular-room", "irregular room uses its stable roomId")
	var irregular_room_label := (
		(_board.get("_map_overlay_layer") as Control).get_node_or_null("RoomLabel_irregular-room") as Label
	)
	TestSupport.check(
		irregular_room_label != null and irregular_room_label.text == "SALA IRREGULAR",
		"room name is rendered as a label on the map"
	)
	TestSupport.check(
		cell00.get("_room_label").is_empty() and cell10.get("_room_label").is_empty(),
		"room name is not drawn over individual cells"
	)
	var regular_cell_style := _cell_at(1, 1).get_theme_stylebox("panel") as StyleBoxFlat
	var cell_overlay := cell00.get("_grid_overlay") as Control
	var cell10_overlay := cell10.get("_grid_overlay") as Control
	TestSupport.check(
		regular_cell_style.corner_radius_top_left == 0
		and cell_overlay != null
		and BoardCellGridOverlay.GRID_LINE_WIDTH == 1.0,
		"map cells use square corners and one-pixel grid outlines"
	)
	TestSupport.check(
		cell10_overlay.get("wall_sides").has("EAST")
		and BoardCellGridOverlay.WALL_LINE_WIDTH == 4.0
		and BoardCellGridOverlay.WALL_FACE_WIDTH == 2.0,
		"room boundaries use outlined pixel walls thicker than the cell grid"
	)
	TestSupport.check(cell00.get("object_ids").has("chair-single"), "single-cell object keeps its identity")
	TestSupport.check(cell11.get("object_ids").has("table-wide") and cell21.get("object_ids").has("table-wide"), "multi-cell object identity maps to each declared cell")
	var table_overlay := (
		(_board.get("_map_overlay_layer") as Control).get_node_or_null("MultiCellObject_table-wide") as TextureRect
	)
	TestSupport.check(
		table_overlay != null and table_overlay.texture != null and table_overlay.size.x >= cell11.size.x * 1.8,
		"multi-cell obstacle sprite spans both occupied cells"
	)
	var occupiable_items := _texts((_board.get("_occupiable_legend") as HFlowContainer).get_children())
	var blocked_items := _texts((_board.get("_non_occupiable_legend") as HFlowContainer).get_children())
	TestSupport.check(occupiable_items.has("Silla"), "legend lists occupiable objects")
	TestSupport.check(blocked_items.has("Mesa"), "legend lists fixed objects as non-occupiable")
	var wall_map: Dictionary = _board.call("_wall_sides_by_coordinate", dto["walls"], 3, 3)
	TestSupport.check(wall_map.get("0:0", []).has("EAST"), "explicit EAST wall is represented")
	TestSupport.check(not wall_map.has("1:0"), "opposite duplicate wall edge is drawn once")
	TestSupport.check(cell00.get("_floor_texture").texture == null, "missing floor asset uses the cell fallback")
	TestSupport.check(cell00.get("_object_visual").texture == null, "missing obstacle asset uses the neutral object fallback")
	TestSupport.check(not bool(cell00.call("_can_drop_data", Vector2.ZERO, {"kind": "character"})), "drop rejects data without a character")
	TestSupport.check(not bool(_cell_at(2, 2).call("_can_drop_data", Vector2.ZERO, {"kind": "character"})), "drop rejects blocked cells")

	var character_cards: GridContainer = _board.get("_characters")
	var card_a: Node = character_cards.get_child(0)
	var card_b: Node = character_cards.get_child(1)
	var drag_preview := card_a.call("_create_drag_preview") as TextureRect
	var multi_cell_overlay_z := (_board.get("_map_overlay_layer") as Control).z_index + 1
	TestSupport.check(
		drag_preview != null
		and not drag_preview.z_as_relative
		and drag_preview.z_index > multi_cell_overlay_z,
		"dragged character preview stays above multi-cell furniture"
	)
	drag_preview.free()
	card_a.pressed.emit()
	cell00.pressed.emit()
	TestSupport.check(cell00.get("character_id") == "person-a", "click selection places a character")
	TestSupport.check(
		(_cell_at(0, 0).get("_character_initial") as Label).text == "E",
		"board cell shows the character initial instead of the portrait"
	)
	TestSupport.check(_board.get("positions").size() == 1, "placement updates logical position state")
	cell10.pressed.emit()
	TestSupport.check(cell00.get("character_id").is_empty() and cell10.get("character_id") == "person-a", "click placement moves an existing character")
	var drag_data := {"kind": "character", "character": card_b.get("character_data"), "portrait": null}
	TestSupport.check(bool(cell00.call("_can_drop_data", Vector2.ZERO, drag_data)), "valid character drag is accepted")
	TestSupport.check(not bool(cell21.call("_can_drop_data", Vector2.ZERO, drag_data)), "drag rejects fixed object cells")
	cell00.call("_drop_data", Vector2.ZERO, drag_data)
	TestSupport.check(cell00.get("character_id") == "person-b", "drop callback places a character")
	TestSupport.check(
		(_cell_at(0, 0).get("_character_initial") as Label).text == "M",
		"dragged character uses its initial on the map"
	)
	TestSupport.check(not bool(cell10.call("_can_drop_data", Vector2.ZERO, drag_data)), "drop rejects a cell occupied by another character")
	var candidate_cell := _cell_at(2, 0) as DeathDokuBoardCell
	var positions_before_notes: int = _board.get("positions").size()
	_board.call("_on_mark_mode_toggled", true)
	candidate_cell.pressed.emit()
	TestSupport.check(
		candidate_cell.empty_marked,
		"Modo X marks an empty occupiable cell when clicked"
	)
	var empty_mark_label := candidate_cell.get("_empty_mark_label") as Label
	TestSupport.check(
		empty_mark_label.get_theme_color("font_color") == Color("#8C1D18")
		and empty_mark_label.get_theme_color("font_outline_color") == Color("#E03C31")
		and empty_mark_label.get_theme_constant("outline_size") == 2,
		"discard X has a crisp bright-red outline around its dark-red stroke"
	)
	TestSupport.check(
		not bool(cell11.call("_can_drop_data", Vector2.ZERO, drag_data))
		and not (cell11 as DeathDokuBoardCell).toggle_empty_mark(),
		"blocked furniture cells cannot receive a manual X"
	)
	var person_a: Dictionary = card_a.get("character_data")
	candidate_cell.call(
		"_drop_data", Vector2.ZERO,
		{"kind": "character", "character": person_a, "portrait": card_a.get_node("Margin/Content/Portrait").texture}
	)
	TestSupport.check(
		candidate_cell.character_id == "person-a"
		and not candidate_cell.empty_marked
		and candidate_cell.candidates.is_empty(),
		"dragging while Modo X is active places a definitive character, not a draft"
	)
	TestSupport.check(
		_board.get("positions").size() == positions_before_notes,
		"X-mode drag updates the real solution position"
	)
	candidate_cell.pressed.emit()
	TestSupport.check(
		candidate_cell.character_id == "person-a",
		"Modo X cannot replace or remove a definitive character"
	)
	cell10.pressed.emit()
	cell10.pressed.emit()
	TestSupport.check(
		not (cell10 as DeathDokuBoardCell).empty_marked,
		"clicking an X-marked cell removes the mark"
	)
	cell10.pressed.emit()
	TestSupport.check(
		(cell10 as DeathDokuBoardCell).empty_marked,
		"Modo X can mark and unmark a free cell without placing a character"
	)
	_board.call("_on_mark_mode_toggled", false)
	_board.call("_on_draft_mode_toggled", true)
	var draft_cell := _cell_at(1, 2) as DeathDokuBoardCell
	var draft_drag := {
		"kind": "character",
		"character": person_a,
		"portrait": card_a.get_node("Margin/Content/Portrait").texture
	}
	draft_cell.call("_drop_data", Vector2.ZERO, draft_drag)
	draft_cell.call(
		"_drop_data",
		Vector2.ZERO,
		{"kind": "character", "character": card_b.get("character_data")}
	)
	var candidate_grid := draft_cell.get("_candidate_grid") as GridContainer
	var first_candidate := candidate_grid.get_child(0) as Label
	var second_candidate := candidate_grid.get_child(1) as Label
	var candidate_style := first_candidate.get_theme_stylebox("normal") as StyleBoxFlat
	TestSupport.check(
		draft_cell.candidates == "EM"
		and draft_cell.character_id.is_empty()
		and first_candidate.text == "E"
		and second_candidate.text == "M"
		and candidate_grid.position.x >= 2.0
		and candidate_grid.size.x >= draft_cell.size.x * 0.8
		and first_candidate.get_theme_font_size("font_size") >= 14
		and candidate_style.bg_color == Color("#FFFDF7", 0.9)
		and candidate_style.border_width_left == 1
		and _board.get("positions").size() == positions_before_notes,
		"Modo Borrador uses large initials with a bordered cream note in each cell"
	)
	_board.call("_on_mark_mode_toggled", true)
	TestSupport.check(
		not bool(_board.get("draft_mode")) and bool(_board.get("mark_mode")),
		"Modo X and Modo Borrador are mutually exclusive"
	)
	_board.call("_on_mark_mode_toggled", false)
	_board.call("_on_draft_mode_toggled", false)
	_board.call("_on_auto_x_toggled", true)
	_board.call("assign_character", draft_cell, card_b.get("character_data"))
	var auto_x_row := _cell_at(0, 2) as DeathDokuBoardCell
	var auto_x_column := _cell_at(1, 0) as DeathDokuBoardCell
	TestSupport.check(
		draft_cell.character_id == "person-b"
		and auto_x_row.empty_marked
		and auto_x_column.empty_marked,
		"Auto-X marks free occupiable cells in the definitive placement row and column"
	)
	TestSupport.check(
		not (_cell_at(2, 2) as DeathDokuBoardCell).empty_marked
		and not (cell11 as DeathDokuBoardCell).empty_marked,
		"Auto-X never marks furniture cells"
	)
	_board.call("_on_auto_x_toggled", false)
	var exported: Dictionary = _board.call("_solution_payload")
	TestSupport.check(exported.get("positions", []).size() == 2, "export includes all definitive placements but no drafts")
	var exported_zero_based := false
	for position: Dictionary in exported.get("positions", []):
		if position.get("characterId") == "person-b" and int(position.get("x", -1)) == 1:
			exported_zero_based = true
	TestSupport.check(exported_zero_based, "export uses zero-based x coordinates")

	_board.call("_build_case_grid", dto)
	await process_frame
	TestSupport.check(_board.get("positions").size() == 2, "rebuilding same case preserves positions")
	TestSupport.check(_cell_at(1, 2).get("character_id") == "person-b", "rebuild restores position presentation")
	var card_after_rebuild: Node = (_board.get("_characters") as GridContainer).get_child(0)
	card_after_rebuild.pressed.emit()
	_cell_at(2, 0).pressed.emit()
	TestSupport.check(_board.get("positions").size() == 1, "clicking an occupied cell with no selection removes the character")

	await process_frame
	var clue_labels: Array = (_board.get("_clues") as VBoxContainer).get_children()
	var clue_texts := _texts(clue_labels)
	TestSupport.check(clue_texts.has("General · Pista general") and clue_texts.has("General · Pista antigua"), "general and legacy clues remain visible")
	var character_clue := card_after_rebuild.get_node("Margin/Content/Clue/Label") as Label
	TestSupport.check(
		character_clue.text == "Pista de Elena",
		"each character clue is displayed in that character's card"
	)
	card_after_rebuild.pressed.emit()
	await process_frame
	clue_texts = _texts((_board.get("_clues") as VBoxContainer).get_children())
	var selected_clue_label := (
		(_board.get("_characters") as GridContainer).get_child(0).get_node("Margin/Content/Clue/Label")
		as Label
	)
	TestSupport.check(
		selected_clue_label.text == "Pista de Elena",
		"selecting a character does not hide that character's associated clue"
	)
	_api.case_hint_received.emit({"level": 2, "text": "Ayuda dos"})
	_api.case_hint_received.emit({"level": 1, "text": "Ayuda uno"})
	await process_frame
	var hint_texts := _texts((_board.get("_clues") as VBoxContainer).get_children())
	TestSupport.check(hint_texts.find("Ayuda 1 · Ayuda uno") < hint_texts.find("Ayuda 2 · Ayuda dos"), "progressive hints display in level order")
	TestSupport.assert_no_forbidden_text(_board, "board has no null or implementation marker text")


func _test_case_reset() -> void:
	var new_case := _make_case("different-case", 3, 3)
	await _show_case(new_case)
	TestSupport.check(_board.get("positions").is_empty(), "loading a different case resets character positions")
	TestSupport.check((_board.get("_hint_history") as Array).is_empty(), "loading a different case resets progressive hints")


func _test_versus_server_assignment() -> void:
	_api.set("selected_mode", "versus")
	_api.set("access_token", "stub-access-token")
	_board.set("case_data", {"id": "client-selected-case"})
	_board.set("_rendered_case_id", "client-selected-case")
	_board.set("versus_match_id", "versus-match-stub")
	_board.call(
		"_on_versus_match_ready",
		{"matchId": "versus-match-stub", "caseId": "server-assigned-case", "status": "IN_PROGRESS"}
	)
	await TestSupport.wait(self, 0.15)
	TestSupport.check(
		_board.get("_rendered_case_id") == "server-assigned-case",
		"versus loads the case selected by the backend"
	)
	TestSupport.check(
		_board.get("case_data").get("id") == "server-assigned-case",
		"versus replaces the initially selected case"
	)
	TestSupport.check(
		not (_board.get("_waiting_overlay") as Control).visible,
		"versus keeps the waiting overlay hidden after the rival connects"
	)
	_board.call(
		"_on_versus_progress_received",
		{"caseId": "server-assigned-case", "opponentName": "SPY", "rival": 0.35}
	)
	TestSupport.check(
		not (_board.get("_waiting_overlay") as Control).visible
		and (_board.get("_versus_status_label") as Label).text.contains("SPY"),
		"versus progress updates the rival status without reopening a modal"
	)
	var result_text: String = _board.call(
		"_format_versus_result",
		false,
		{
			"player1": "camila-id",
			"player1Name": "Camila",
			"player2": "spy-id",
			"player2Name": "SPY",
			"winnerId": "camila-id",
			"winnerName": "Camila",
			"timeSeconds": 203,
			"solution": []
		}
	)
	TestSupport.check(
		result_text.contains("SPY: " + _board.tr("BOARD_VERSUS_NOT_FINISHED")),
		"versus explains that the rival did not solve before the match ended"
	)
	TestSupport.check(
		result_text.contains(_board.tr("BOARD_VERSUS_RIVAL_PROGRESS") % ["SPY", 35]),
		"versus result includes the rival's final observed progress percentage"
	)
	_board.call("_show_versus_waiting", "BOARD_CREATING_MATCH")
	TestSupport.check(
		(_board.get("_waiting_message") as Label).text == "Esperando jugador...",
		"versus shows that it is waiting for another player"
	)
	_board.set("versus_match_id", "")
	_board.set("case_data", {})
	_board.call("_on_api_error", 503, "UPSTREAM_UNAVAILABLE")
	TestSupport.check(
		(_board.get("_waiting_overlay") as Control).visible
		and _board.get("_versus_retry_elapsed") > 0.0,
		"temporary matchmaking failures keep the waiting panel open and schedule a retry"
	)
	_api.backend_available.emit()


func _test_timed_countdown_and_expiry() -> void:
	_api.set("selected_mode", "timed")
	var now := int(Time.get_unix_time_from_system())
	_board.call(
		"_on_timed_match_created",
		{"matchId": "timed-integer-clock", "startedAt": now, "deadline": now + 300}
	)
	TestSupport.check(
		_board.get("_timed_deadline_unix") == now + 300,
		"timed mode reads Unix integer timestamps from the backend"
	)

	_board.set("_timed_deadline_unix", now + 20)
	_board.call("_update_timer")
	var timer := _board.get("_timer_label") as Label
	var warning_style := timer.get_theme_stylebox("normal") as StyleBoxFlat
	TestSupport.check(
		warning_style.bg_color == Color("#F5D78E"),
		"timed countdown uses an amber background under 30 seconds"
	)
	_board.set("_timed_deadline_unix", now + 8)
	_board.call("_update_timer")
	var critical_style := timer.get_theme_stylebox("normal") as StyleBoxFlat
	TestSupport.check(
		critical_style.border_color == Color("#C93B2B"),
		"timed countdown uses a red border in the final 10 seconds"
	)

	_board.set("_timed_deadline_unix", now - 1)
	_board.call("_finish_timed_match")
	TestSupport.check(_board.get("_timed_out"), "expired timed match is locked idempotently")
	TestSupport.check(
		is_instance_valid(_board.get("_modal_layer")),
		"timeout displays the pixel-art result modal"
	)
	TestSupport.check(
		_board.get("_timed_match_started") == false,
		"timeout stops the local match clock"
	)
	TestSupport.check(timer.text == "00:00", "expired timed countdown is displayed as 00:00")
	var timed_cells: Array = _board.get("cells")
	if not timed_cells.is_empty():
		TestSupport.check(
			(timed_cells[0] as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"timeout blocks board cell input"
		)


func _test_object_legend_deduplication() -> void:
	var dto := _make_case("legend-duplicates", 1, 9)
	for cell: Dictionary in dto["cells"]:
		if int(cell["x"]) < 2 or int(cell["x"]) >= 5:
			cell["occupable"] = false
	dto["objects"] = [
		{"id": "bookcase-a", "type": "BOOKCASE", "name": "Estantería", "visualId": "obstacle.bookcase", "cells": [{"x": 0, "y": 0}]},
		{"id": "bookcase-b", "type": "BOOKCASE", "name": "Estantería", "visualId": "obstacle.bookcase", "cells": [{"x": 1, "y": 0}]},
		{"id": "carpet-single", "type": "CARPET", "name": "Alfombra sencilla", "visualId": "obstacle.carpet", "cells": [{"x": 2, "y": 0}]},
		{"id": "carpet-double", "type": "CARPET", "name": "Alfombra doble", "visualId": "obstacle.carpet.double", "cells": [{"x": 3, "y": 0}, {"x": 4, "y": 0}]},
		{"id": "table-single-a", "type": "TABLE", "name": "Mesa sencilla", "visualId": "obstacle.table", "cells": [{"x": 5, "y": 0}]},
		{"id": "table-single-b", "type": "TABLE", "name": "Mesa sencilla", "visualId": "obstacle.table", "cells": [{"x": 6, "y": 0}]},
		{"id": "table-double", "type": "TABLE", "name": "Mesa doble", "visualId": "obstacle.table.double", "cells": [{"x": 7, "y": 0}, {"x": 8, "y": 0}]}
	]
	await _show_case(dto)
	await process_frame
	var blocked_items := _texts((_board.get("_non_occupiable_legend") as HFlowContainer).get_children())
	var occupiable_items := _texts((_board.get("_occupiable_legend") as HFlowContainer).get_children())
	var carpet_count := 0
	for item_label: String in occupiable_items:
		if item_label.begins_with("Alfombra"):
			carpet_count += 1
	TestSupport.check(
		blocked_items.count("Estantería") == 1,
		"repeated non-occupiable objects share one legend entry"
	)
	TestSupport.check(
		carpet_count == 1,
		"single- and double-carpet variants share one legend entry"
	)
	TestSupport.check(
		blocked_items.count("Mesa") == 1 and not blocked_items.has("Mesa doble") and not blocked_items.has("Mesa sencilla"),
		"multiple simple and double tables display once with their base name"
	)


func _test_erase_mode() -> void:
	var dto := _make_case("erase-case", 2, 3)
	dto["characters"] = [
		{"id": "person-a", "name": "Elena", "role": "SUSPECT"},
		{"id": "person-b", "name": "Mario", "role": "SUSPECT"}
	]
	await _show_case(dto)
	await process_frame
	var placed_cell := _cell_at(0, 0) as DeathDokuBoardCell
	var x_cell := _cell_at(1, 0) as DeathDokuBoardCell
	var draft_cell := _cell_at(2, 0) as DeathDokuBoardCell
	_board.call("assign_character", placed_cell, dto["characters"][0])
	x_cell.set_empty_mark(true)
	_board.call("_on_draft_mode_toggled", true)
	_board.call("assign_character", draft_cell, dto["characters"][1])
	_board.call("_on_erase_mode_toggled", true)
	draft_cell.pressed.emit()
	TestSupport.check(
		draft_cell.candidates.is_empty(),
		"erase mode clears draft candidate initials from a clicked cell"
	)
	x_cell.pressed.emit()
	TestSupport.check(not x_cell.empty_marked, "erase mode clears an X from a clicked cell")
	placed_cell.pressed.emit()
	TestSupport.check(
		placed_cell.character_id.is_empty() and _board.get("positions").is_empty(),
		"erase mode removes a definitive character from the solution"
	)


func _make_case(case_id: String, rows: int, columns: int) -> Dictionary:
	var cells: Array[Dictionary] = []
	for y in rows:
		for x in columns:
			cells.append({"x": x, "y": y, "occupable": true, "type": "ROOM", "name": "Sala"})
	return {
		"id": case_id,
		"title": "Caso de prueba",
		"category": "HOGAR",
		"rows": rows,
		"columns": columns,
		"cells": cells,
		"characters": [{"id": "person-a", "name": "Elena", "role": "SUSPECT"}],
		"clues": []
	}


func _show_case(dto: Dictionary) -> void:
	_board.set("case_data", {"id": dto.get("id", "")})
	_api.case_loaded.emit(dto)
	await process_frame


func _cell_at(x: int, y: int) -> Node:
	for cell in _board.get("cells"):
		if int(cell.get("cell_x")) == x and int(cell.get("cell_y")) == y:
			return cell
	return null


func _texts(nodes: Array) -> Array[String]:
	var values: Array[String] = []
	for node: Node in nodes:
		_collect_texts(node, values)
	return values


func _button_texts(node: Node) -> Array[String]:
	var values: Array[String] = []
	_collect_button_texts(node, values)
	return values


func _collect_button_texts(node: Node, values: Array[String]) -> void:
	if node is Button:
		values.append((node as Button).text)
	for child: Node in node.get_children():
		_collect_button_texts(child, values)


func _buttons(node: Node) -> Array[Button]:
	var values: Array[Button] = []
	_collect_buttons(node, values)
	return values


func _collect_buttons(node: Node, values: Array[Button]) -> void:
	if node is Button:
		values.append(node as Button)
	for child: Node in node.get_children():
		_collect_buttons(child, values)


func _collect_texts(node: Node, values: Array[String]) -> void:
	if node is Label:
		values.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_texts(child, values)


func _count_texture_rects(node: Node) -> int:
	var count := 1 if node is TextureRect else 0
	for child: Node in node.get_children():
		count += _count_texture_rects(child)
	return count
