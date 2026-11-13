class_name DeathDokuBoardPositionState
extends RefCounted

## Logical character positions, independent from the controls used to display them.

var case_id: String = ""
var rows: int = 0
var columns: int = 0
var _occupiable: Dictionary = {}
var _positions: Dictionary = {} # characterId -> Vector2i


func configure(new_case_id: String, new_rows: int, new_columns: int, occupiable: Dictionary) -> void:
	if case_id != new_case_id:
		_positions.clear()
	case_id = new_case_id
	rows = new_rows
	columns = new_columns
	_occupiable = occupiable.duplicate(true)
	for character_id: String in _positions.keys():
		var point: Vector2i = _positions[character_id]
		if not is_valid_cell(point.x, point.y):
			_positions.erase(character_id)


func reset() -> void:
	case_id = ""
	rows = 0
	columns = 0
	_occupiable.clear()
	_positions.clear()


func is_valid_cell(x: int, y: int) -> bool:
	return x >= 0 and x < columns and y >= 0 and y < rows and bool(_occupiable.get(_key(x, y), false))


func character_at(x: int, y: int) -> String:
	for character_id: String in _positions:
		var point: Vector2i = _positions[character_id]
		if point.x == x and point.y == y:
			return character_id
	return ""


func position_for(character_id: String) -> Vector2i:
	return _positions.get(character_id, Vector2i(-1, -1))


func place(character_id: String, x: int, y: int) -> bool:
	if not can_place(character_id, x, y):
		return false
	_positions[character_id] = Vector2i(x, y)
	return true


func can_place(character_id: String, x: int, y: int) -> bool:
	if character_id.strip_edges().is_empty() or not is_valid_cell(x, y):
		return false
	var occupant := character_at(x, y)
	return occupant.is_empty() or occupant == character_id


func remove(character_id: String) -> bool:
	return _positions.erase(character_id)


func remove_at(x: int, y: int) -> String:
	var character_id := character_at(x, y)
	if not character_id.is_empty():
		_positions.erase(character_id)
	return character_id


func export_payload() -> Dictionary:
	var exported: Array[Dictionary] = []
	var ids: Array[String] = []
	for character_id: String in _positions:
		ids.append(character_id)
	ids.sort()
	for character_id: String in ids:
		var point: Vector2i = _positions[character_id]
		exported.append({"characterId": character_id, "x": point.x, "y": point.y})
	return {"positions": exported}


func _key(x: int, y: int) -> String:
	return "%d:%d" % [x, y]
