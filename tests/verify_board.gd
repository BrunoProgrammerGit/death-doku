extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")
const PositionState = preload("res://scenes/board/BoardPositionState.gd")
const VISUAL_CATALOG = preload("res://data/case_visual_catalog.gd")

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


func _test_board_dimensions() -> void:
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
		if x == 2 and y == 2:
			cell["occupable"] = false
		if x == 0 and y == 0:
			cell["visual"] = {"floorId": "missing.floor", "obstacleId": "missing.obstacle"}
	dto["objects"] = [
		{"id": "chair-single", "type": "CHAIR", "name": "Silla", "cells": [{"x": 0, "y": 0}]},
		{"id": "table-wide", "type": "TABLE", "cells": [{"x": 1, "y": 1}, {"x": 2, "y": 1}]}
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
	var cells: Array = _board.get("cells")
	var cell00: Node = _cell_at(0, 0)
	var cell10: Node = _cell_at(1, 0)
	var cell11: Node = _cell_at(1, 1)
	var cell21: Node = _cell_at(2, 1)
	TestSupport.check(cell00.get("room_id") == "irregular-room", "irregular room uses its stable roomId")
	TestSupport.check(cell00.get("_room_label") == "Sala irregular", "room name appears on its first cell")
	TestSupport.check(cell10.get("_room_label").is_empty(), "room name is not repeated on every cell")
	TestSupport.check(cell00.get("object_ids").has("chair-single"), "single-cell object keeps its identity")
	TestSupport.check(cell11.get("object_ids").has("table-wide") and cell21.get("object_ids").has("table-wide"), "multi-cell object identity maps to each declared cell")
	var wall_map: Dictionary = _board.call("_wall_sides_by_coordinate", dto["walls"], 3, 3)
	TestSupport.check(wall_map.get("0:0", []).has("EAST"), "explicit EAST wall is represented")
	TestSupport.check(not wall_map.has("1:0"), "opposite duplicate wall edge is drawn once")
	TestSupport.check(cell00.get("_floor_texture").texture == null, "missing floor asset uses the cell fallback")
	TestSupport.check(cell00.get("_object_visual").texture == null, "missing obstacle asset uses the neutral object fallback")
	TestSupport.check(not bool(cell00.call("_can_drop_data", Vector2.ZERO, {"kind": "character"})), "drop rejects data without a character")
	TestSupport.check(not bool(_cell_at(2, 2).call("_can_drop_data", Vector2.ZERO, {"kind": "character"})), "drop rejects blocked cells")

	var character_cards: VBoxContainer = _board.get("_characters")
	var card_a: Node = character_cards.get_child(0)
	var card_b: Node = character_cards.get_child(1)
	card_a.pressed.emit()
	cell00.pressed.emit()
	TestSupport.check(cell00.get("character_id") == "person-a", "click selection places a character")
	TestSupport.check(_board.get("positions").size() == 1, "placement updates logical position state")
	cell10.pressed.emit()
	TestSupport.check(cell00.get("character_id").is_empty() and cell10.get("character_id") == "person-a", "click placement moves an existing character")
	var drag_data := {"kind": "character", "character": card_b.get("character_data"), "portrait": null}
	TestSupport.check(bool(cell00.call("_can_drop_data", Vector2.ZERO, drag_data)), "valid character drag is accepted")
	cell00.call("_drop_data", Vector2.ZERO, drag_data)
	TestSupport.check(cell00.get("character_id") == "person-b", "drop callback places a character")
	TestSupport.check(not bool(cell10.call("_can_drop_data", Vector2.ZERO, drag_data)), "drop rejects a cell occupied by another character")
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
	var card_after_rebuild: Node = (_board.get("_characters") as VBoxContainer).get_child(0)
	card_after_rebuild.pressed.emit()
	_cell_at(0, 0).pressed.emit()
	TestSupport.check(_board.get("positions").size() == 1, "clicking an occupied cell with no selection removes the character")

	await process_frame
	var clue_labels: Array = (_board.get("_clues") as VBoxContainer).get_children()
	var clue_texts := _texts(clue_labels)
	TestSupport.check(clue_texts.has("General · Pista general") and clue_texts.has("General · Pista antigua"), "general and legacy clues remain visible")
	TestSupport.check(not clue_texts.has("Elena · Pista de Elena"), "individual clue is hidden until its character is selected")
	card_after_rebuild.pressed.emit()
	await process_frame
	clue_texts = _texts((_board.get("_clues") as VBoxContainer).get_children())
	TestSupport.check(clue_texts.has("Elena · Pista de Elena"), "selecting a character identifies its individual clue")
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
		if node is Label:
			values.append((node as Label).text)
	return values
