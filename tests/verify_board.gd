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
	_test_position_state()
	_test_updated_visual_assets()
	await _test_case_folder_transition()
	await _test_offline_demo_case_fallback()
	await _test_board_dimensions()
	await _test_case_visuals_and_interaction()
	await _test_case_reset()
	var exit_code := TestSupport.finish("verify_board")
	_board.queue_free()
	await process_frame
	quit(exit_code)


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
		"local demo case is clearly marked as offline"
	)
	var demo_characters := _board.get("_characters") as GridContainer
	TestSupport.check(
		demo_characters.get_child_count() == 4,
		"local demo renders all suspect and victim character cards"
	)
	var demo_character := demo_characters.get_child(0) as DeathDokuCharacterCard
	TestSupport.check(
		demo_character.portrait.visible and demo_character.portrait.texture != null,
		"local demo character card shows its portrait"
	)
	TestSupport.check(
		demo_character.get_theme_stylebox("normal") is StyleBoxTexture
		and demo_character.portrait.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and demo_character.custom_minimum_size.y >= 194.0,
		"character cards use pixel-wood frames and crisp portrait scaling"
	)
	var clue_panel_rect := demo_character.clue_panel.get_global_rect()
	var card_rect := demo_character.get_global_rect()
	TestSupport.check(
		clue_panel_rect.position.y >= card_rect.position.y
		and clue_panel_rect.end.y <= card_rect.end.y
		and demo_character.clue_label.get_combined_minimum_size().y <= demo_character.clue_label.size.y + 1.0,
		"character clue text stays within its paper strip and card frame"
	)
	TestSupport.check(
		(demo_character.get_node("Margin/Content/Clue/Label") as Label).text
		== "Vi a Mateo junto a la mesa a las 21:00.",
		"local demo clue appears on its associated character card"
	)
	var victim_card := demo_characters.get_child(3) as DeathDokuCharacterCard
	var victim_data: Dictionary = victim_card.get("character_data")
	TestSupport.check(
		victim_data.get("name") == "Valeria Ríos"
		and victim_data.get("role") == "VICTIM"
		and victim_data.get("is_victim") == true,
		"local demo includes Valeria as a named victim character"
	)
	TestSupport.check(
		not victim_card.clue_panel.visible
		and victim_card.victim_note_panel.visible
		and victim_card.victim_mark.visible
		and victim_card.victim_note_label.text == "La Víctima. Ocupa la última posición libre.",
		"victim card shows an X and placement note without any clue panel"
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
	var room_label_style: StyleBoxTexture
	if library_label != null:
		room_label_style = library_label.get_theme_stylebox("normal") as StyleBoxTexture
	TestSupport.check(
		room_label_style != null
		and room_label_style.texture != null
		and room_label_style.texture_margin_left == 6.0
		and library_label.size.x < demo_overlay.size.x * 0.75,
		"room name uses a compact pixel-paper label rather than a full-width bar"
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
		and back_button.get_theme_stylebox("normal") is StyleBoxTexture,
		"header button keeps compact dimensions and pixel-paper styling"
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
	TestSupport.check(
		button_texts.has("X")
		and not button_texts.has(_board.tr("BOARD_NOTES")),
		"one X button handles candidate notes and empty-cell marks"
	)
	var compact_buttons := true
	for button: Button in _buttons(_board):
		if button is DeathDokuCharacterCard:
			continue
		if (
			button.custom_minimum_size.x > 140.0
			or button.custom_minimum_size.y > 34.0
			or button.size_flags_horizontal == Control.SIZE_EXPAND_FILL
		):
			compact_buttons = false
	TestSupport.check(compact_buttons, "action buttons remain compact and do not stretch across panels")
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
		and BoardCellGridOverlay.WALL_LINE_WIDTH == 7.0
		and BoardCellGridOverlay.WALL_FACE_WIDTH == 4.0,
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
	var occupiable_items := _texts((_board.get("_occupiable_legend") as HBoxContainer).get_children())
	var blocked_items := _texts((_board.get("_non_occupiable_legend") as HBoxContainer).get_children())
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
	TestSupport.check(
		bool(candidate_cell.call("_can_drop_data", Vector2.ZERO, {"kind": "character", "character": card_a.get("character_data")})),
		"X mark mode accepts a dragged character as a candidate on a free cell"
	)
	candidate_cell.call("_drop_data", Vector2.ZERO, {"kind": "character", "character": card_a.get("character_data")})
	candidate_cell.call("_drop_data", Vector2.ZERO, drag_data)
	var candidate_grid := candidate_cell.get("_candidate_grid") as GridContainer
	TestSupport.check(
		candidate_cell.candidates == "EM"
		and candidate_grid.get_child_count() == 2
		and candidate_grid.size == Vector2(36, 36)
		and (candidate_grid.get_child(0) as Label).text == "E"
		and (candidate_grid.get_child(1) as Label).text == "M"
		and (candidate_grid.get_child(0) as Label).get_theme_font_size("font_size") == 8,
		"X mark mode adds small character initials to the cell like Sudoku candidates"
	)
	TestSupport.check(
		candidate_cell.character_id.is_empty()
		and _board.get("positions").size() == positions_before_notes,
		"candidate notes do not place characters or enter the solution"
	)
	candidate_cell.pressed.emit()
	TestSupport.check(
		candidate_cell.empty_marked
		and candidate_cell.candidates.is_empty()
		and bool((candidate_cell.get("_empty_mark_label") as Label).visible),
		"clicking in X mark mode marks an empty cell and clears its candidate initials"
	)
	candidate_cell.pressed.emit()
	TestSupport.check(not candidate_cell.empty_marked, "clicking an X-marked cell removes the mark")
	cell10.pressed.emit()
	TestSupport.check(
		cell10.get("character_id") == "person-a",
		"X mark mode does not remove a character from an occupied cell"
	)
	_board.call("_on_mark_mode_toggled", false)
	var exported: Dictionary = _board.call("_solution_payload")
	TestSupport.check(exported.get("positions", []).size() == 2, "export includes all placed characters")
	var exported_zero_based := false
	for position: Dictionary in exported.get("positions", []):
		if position.get("characterId") == "person-b" and int(position.get("x", -1)) == 0:
			exported_zero_based = true
	TestSupport.check(exported_zero_based, "export uses zero-based x coordinates")

	_board.call("_build_case_grid", dto)
	await process_frame
	TestSupport.check(_board.get("positions").size() == 2, "rebuilding same case preserves positions")
	TestSupport.check(_cell_at(0, 0).get("character_id") == "person-b", "rebuild restores position presentation")
	var card_after_rebuild: Node = (_board.get("_characters") as GridContainer).get_child(0)
	card_after_rebuild.pressed.emit()
	_cell_at(0, 0).pressed.emit()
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
