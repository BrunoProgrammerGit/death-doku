class_name DeathDokuGameBoard extends Control

const GOLD := Color("#F39C12")
const MUTED := Color("#D0CFD4")
const PANEL := Color("#2A2A32")
const ACCENT_RED := Color("#E74C3C")
const CATEGORY_BACKGROUNDS := {
	"HOGAR": "res://assets/backgrounds/bg_hogar.png",
	"OFICINAS": "res://assets/backgrounds/bg_oficinas.png",
	"TRABAJO": "res://assets/backgrounds/bg_trabajo.png",
	"TURISTICO": "res://assets/backgrounds/bg_turistico.png"
}
const CATEGORY_TINTS := {
	"HOGAR": Color("#292523"),
	"OFICINAS": Color("#22252A"),
	"TRABAJO": Color("#292720"),
	"TURISTICO": Color("#20272A")
}
const CHARACTER_CARD_SCENE: PackedScene = preload("res://scenes/board/CharacterCard.tscn")
const VISUAL_CATALOG := preload("res://data/case_visual_catalog.gd")
const SafeText := preload("res://core/SafeText.gd")
const BoardPositionState = preload("res://scenes/board/BoardPositionState.gd")

var case_data: Dictionary = {}
var cells: Array[DeathDokuBoardCell] = []
var positions: Array[Dictionary]:
	get:
		return _position_state.export_payload().get("positions", [])
var selected_cell: DeathDokuBoardCell
var selected_character: Dictionary = {}
var note_mode: bool = false
var elapsed_seconds: int = 0
var time_limit_seconds: int = 600
var timed_match_id: String = ""
var classic_attempt_id: String = ""
var versus_match_id: String = ""
var hint_level: int = 1
var _timed_match_started: bool = false
var _timed_deadline_unix: int = 0
var _server_clock_offset: float = 0.0
var _api_x_offset: int = 0
var _api_y_offset: int = 0
var _default_floor_id: String = ""
var _versus_waiting: bool = false
var _elapsed_remainder: float = 0.0
var _poll_elapsed: float = 0.0
var _result_open: bool = false
var _result_dialog_shown: bool = false
var _request_started: bool = false
## Set on auth_logged_out: stops timers/polling and blocks every server send.
var _session_ended: bool = false
var _layout_initialized: bool = false
var _case_title: Label
var _status: Label
var _timer_label: Label
var _characters: VBoxContainer
var _clues: VBoxContainer
var _grid: GridContainer
var _board_layout: SplitContainer
var _board_aspect: AspectRatioContainer
var _side_panel: PanelContainer
var _notes_input: LineEdit
var _opponent_progress: ProgressBar
var _progress_label: Label
var _background_image: TextureRect
var _background_tint: ColorRect
var _board_scroll: ScrollContainer
var _zoom_label: Label
var _zoom: float = 1.0
var _rendered_case_id: String = ""
var _position_state: RefCounted = BoardPositionState.new()
var _clue_data: Array = []
var _hint_history: Array[Dictionary] = []


func _ready() -> void:
	_build_interface()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_connect_api_signals()
	case_data = APIService.selected_case
	if case_data.is_empty() or not case_data.has("id"):
		_status.text = tr("BOARD_SELECT_CASE")
		return
	_case_title.text = SafeText.text(case_data.get("title"), tr("BOARD_TITLE"))
	if _case_title.text == tr("BOARD_TITLE"):
		_case_title.text = SafeText.text(case_data.get("name"), tr("BOARD_TITLE"))
	time_limit_seconds = SafeText.integer(
		case_data.get("timeLimitSeconds"), SafeText.integer(case_data.get("time_limit_seconds"), 600)
	)
	_status.text = tr("BOARD_LOADING_CASE")
	APIService.load_case(SafeText.text(case_data.get("id"), ""))


func _exit_tree() -> void:
	_disconnect_api_signals()


func _process(delta: float) -> void:
	if _session_ended or case_data.is_empty() or _result_open:
		return
	if APIService.selected_mode != "timed" or _timed_match_started:
		_elapsed_remainder += delta
		if _elapsed_remainder >= 1.0:
			var whole_seconds := int(_elapsed_remainder)
			_elapsed_remainder -= whole_seconds
			elapsed_seconds += whole_seconds
	if APIService.selected_mode == "timed" and _timed_match_started:
		if _remaining_seconds() <= 0:
			_finish_timed_match(false)
	_update_timer()
	if APIService.selected_mode == "versus" and not versus_match_id.is_empty():
		_poll_elapsed += delta
		if _poll_elapsed >= 3.0:
			_poll_elapsed = 0.0
			if _versus_waiting:
				APIService.load_open_versus_matches()
			else:
				APIService.load_versus_progress(versus_match_id)


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#1E1E24")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_background_image = TextureRect.new()
	_background_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background_image.modulate.a = 0.52
	_background_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background_image)
	_background_tint = ColorRect.new()
	_background_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background_tint.color = Color("#121214", 0.64)
	_background_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background_tint)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	_case_title = Label.new()
	_case_title.text = tr("BOARD_TITLE")
	_case_title.add_theme_font_size_override("font_size", 25)
	_case_title.add_theme_color_override("font_color", GOLD)
	_case_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_case_title)
	_timer_label = Label.new()
	_timer_label.add_theme_font_size_override("font_size", 20)
	header.add_child(_timer_label)
	var zoom_out := _button("−")
	zoom_out.custom_minimum_size.x = 42
	zoom_out.tooltip_text = tr("BOARD_ZOOM_OUT")
	zoom_out.pressed.connect(_change_zoom.bind(-0.15))
	header.add_child(zoom_out)
	_zoom_label = Label.new()
	_zoom_label.text = "100%"
	_zoom_label.custom_minimum_size.x = 52
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(_zoom_label)
	var zoom_in := _button("+")
	zoom_in.custom_minimum_size.x = 42
	zoom_in.tooltip_text = tr("BOARD_ZOOM_IN")
	zoom_in.pressed.connect(_change_zoom.bind(0.15))
	header.add_child(zoom_in)
	var zoom_fit := _button("↺")
	zoom_fit.custom_minimum_size.x = 42
	zoom_fit.tooltip_text = tr("BOARD_ZOOM_RESET")
	zoom_fit.pressed.connect(_reset_zoom)
	header.add_child(zoom_fit)
	var back_button := _button(tr("UI_BACK"))
	back_button.pressed.connect(_leave_board)
	header.add_child(back_button)

	_board_layout = SplitContainer.new()
	_board_layout.split_offset = 180
	_board_layout.touch_dragger_enabled = true
	_board_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_scroll = ScrollContainer.new()
	_board_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_board_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layout.add_child(_board_scroll)
	_board_scroll.add_child(_board_layout)

	var board_panel := _panel()
	board_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_layout.add_child(board_panel)
	var board_margin := MarginContainer.new()
	board_margin.add_theme_constant_override("margin_left", 12)
	board_margin.add_theme_constant_override("margin_right", 12)
	board_margin.add_theme_constant_override("margin_top", 12)
	board_margin.add_theme_constant_override("margin_bottom", 12)
	board_panel.add_child(board_margin)
	var board_center := CenterContainer.new()
	board_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_margin.add_child(board_center)
	_board_aspect = AspectRatioContainer.new()
	_board_aspect.ratio = 1.0
	_board_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_board_aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_center.add_child(_board_aspect)
	_grid = GridContainer.new()
	_grid.columns = 9
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 3)
	_grid.add_theme_constant_override("v_separation", 3)
	_board_aspect.add_child(_grid)

	_side_panel = _panel()
	_side_panel.custom_minimum_size = Vector2(270, 300)
	_side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_layout.add_child(_side_panel)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	_side_panel.add_child(side)
	var characters_title := _section_title(tr("BOARD_CHARACTERS"))
	side.add_child(characters_title)
	var drag_instruction := Label.new()
	drag_instruction.text = tr("BOARD_DRAG_INSTRUCTION")
	drag_instruction.add_theme_color_override("font_color", MUTED)
	drag_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(drag_instruction)
	var character_scroll := ScrollContainer.new()
	character_scroll.custom_minimum_size.y = 96
	character_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(character_scroll)
	_characters = VBoxContainer.new()
	_characters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_characters.add_theme_constant_override("separation", 6)
	character_scroll.add_child(_characters)

	var clues_title := _section_title(tr("BOARD_CLUES"))
	side.add_child(clues_title)
	var clues_scroll := ScrollContainer.new()
	clues_scroll.custom_minimum_size.y = 90
	side.add_child(clues_scroll)
	_clues = VBoxContainer.new()
	_clues.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clues_scroll.add_child(_clues)
	var hint_button := _button(tr("BOARD_GET_HINT"))
	hint_button.pressed.connect(_request_hint)
	side.add_child(hint_button)
	var notes_toggle := CheckButton.new()
	notes_toggle.text = tr("BOARD_NOTES")
	notes_toggle.toggled.connect(func(enabled: bool): note_mode = enabled)
	side.add_child(notes_toggle)
	_notes_input = LineEdit.new()
	_notes_input.placeholder_text = tr("BOARD_CANDIDATE_HINT")
	side.add_child(_notes_input)
	var validate_button := _button(tr("BOARD_VALIDATE"))
	validate_button.pressed.connect(_validate_solution)
	side.add_child(validate_button)

	var footer := HBoxContainer.new()
	layout.add_child(footer)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", MUTED)
	footer.add_child(_status)
	_progress_label = Label.new()
	_progress_label.text = tr("BOARD_RIVAL_PROGRESS")
	_progress_label.visible = false
	footer.add_child(_progress_label)
	_opponent_progress = ProgressBar.new()
	_opponent_progress.custom_minimum_size.x = 180
	_opponent_progress.max_value = 1.0
	_opponent_progress.visible = false
	footer.add_child(_opponent_progress)
	_update_responsive_layout()


func _connect_api_signals() -> void:
	APIService.case_loaded.connect(_on_case_loaded)
	APIService.case_validated.connect(_on_case_validated)
	APIService.classic_match_created.connect(_on_classic_match_created)
	APIService.classic_attempt_finished.connect(_on_classic_attempt_finished)
	APIService.case_hint_received.connect(_on_hint_received)
	APIService.timed_match_created.connect(_on_timed_match_created)
	APIService.timed_match_finished.connect(_on_timed_match_finished)
	APIService.versus_matches_loaded.connect(_on_open_matches_loaded)
	APIService.versus_match_created.connect(_on_versus_match_ready)
	APIService.versus_match_joined.connect(_on_versus_match_ready)
	APIService.versus_progress_received.connect(_on_versus_progress_received)
	APIService.versus_result_received.connect(_on_versus_result_received)
	APIService.api_error.connect(_on_api_error)
	APIService.feature_unavailable.connect(_on_feature_unavailable)
	APIService.auth_logged_out.connect(_on_logged_out)


func _disconnect_api_signals() -> void:
	_disconnect_signal(APIService.case_loaded, _on_case_loaded)
	_disconnect_signal(APIService.case_validated, _on_case_validated)
	_disconnect_signal(APIService.classic_match_created, _on_classic_match_created)
	_disconnect_signal(APIService.classic_attempt_finished, _on_classic_attempt_finished)
	_disconnect_signal(APIService.case_hint_received, _on_hint_received)
	_disconnect_signal(APIService.timed_match_created, _on_timed_match_created)
	_disconnect_signal(APIService.timed_match_finished, _on_timed_match_finished)
	_disconnect_signal(APIService.versus_matches_loaded, _on_open_matches_loaded)
	_disconnect_signal(APIService.versus_match_created, _on_versus_match_ready)
	_disconnect_signal(APIService.versus_match_joined, _on_versus_match_ready)
	_disconnect_signal(APIService.versus_progress_received, _on_versus_progress_received)
	_disconnect_signal(APIService.versus_result_received, _on_versus_result_received)
	_disconnect_signal(APIService.api_error, _on_api_error)
	_disconnect_signal(APIService.feature_unavailable, _on_feature_unavailable)
	_disconnect_signal(APIService.auth_logged_out, _on_logged_out)


func _disconnect_signal(source: Signal, callback: Callable) -> void:
	if source.is_connected(callback):
		source.disconnect(callback)


func _update_responsive_layout() -> void:
	if not is_instance_valid(_board_layout):
		return
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 900
	if not _layout_initialized or _board_layout.vertical != compact:
		_board_layout.vertical = compact
		_board_layout.split_offset = (
			maxi(80, int(viewport_size.y * 0.58)) if compact else int(viewport_size.x * 0.68)
		)
		_layout_initialized = true
	_side_panel.custom_minimum_size = (Vector2(0, 280) if compact else Vector2(270, 300))
	_update_board_size()


func _change_zoom(delta: float) -> void:
	_zoom = clampf(_zoom + delta, 0.65, 1.75)
	_update_board_size()


func _reset_zoom() -> void:
	_zoom = 1.0
	_update_board_size()


func _update_board_size() -> void:
	if not is_instance_valid(_board_aspect) or not is_instance_valid(_zoom_label):
		return
	_zoom_label.text = "%d%%" % roundi(_zoom * 100.0)
	var rows := maxi(1, SafeText.integer(case_data.get("rows"), 1))
	var columns := maxi(1, SafeText.integer(case_data.get("columns"), 1))
	var viewport_size := get_viewport_rect().size
	var available_width := viewport_size.x * (0.58 if viewport_size.x >= 900 else 0.9)
	var available_height := viewport_size.y * (0.58 if viewport_size.x >= 900 else 0.38)
	var fit_cell := minf(available_width / float(columns), available_height / float(rows))
	var cell_size := clampf(fit_cell, 42.0, 84.0) * _zoom
	_board_aspect.ratio = float(columns) / float(rows)
	_board_aspect.custom_minimum_size = Vector2(columns * cell_size, rows * cell_size)
	for cell in cells:
		cell.custom_minimum_size = Vector2(cell_size, cell_size)


func _on_case_loaded(dto: Dictionary) -> void:
	if _session_ended:
		return
	if SafeText.text(dto.get("id"), "") != SafeText.text(case_data.get("id"), ""):
		return
	if not _validate_case_dto(dto):
		_status.text = tr("BOARD_CASE_INVALID")
		UIManager.show_toast(_status.text, "error")
		return
	if APIService.selected_mode == "classic":
		APIService.classic_match_id = ""
		classic_attempt_id = ""
	var new_case_id := SafeText.text(dto.get("id"), "")
	if _rendered_case_id != new_case_id:
		selected_character.clear()
		_hint_history.clear()
		hint_level = 1
	_rendered_case_id = new_case_id
	case_data = dto
	APIService.selected_case = dto
	_case_title.text = SafeText.text(dto.get("title"), tr("BOARD_TITLE"))
	var case_visuals: Variant = dto.get("visuals", {})
	var background_id := ""
	if case_visuals is Dictionary:
		background_id = SafeText.text(case_visuals.get("backgroundId"), "")
		_default_floor_id = SafeText.text(case_visuals.get("floorId"), "")
	else:
		_default_floor_id = ""
	_apply_category_background(SafeText.text(dto.get("category"), ""), background_id)
	_build_case_grid(dto)
	_build_character_cards(dto.get("characters", []))
	_clue_data = dto.get("clues", []).duplicate(true) if dto.get("clues") is Array else []
	_render_clues()
	_status.text = tr("OFFLINE_DEMO_STATUS") if APIService.offline_mode else tr("BOARD_READY")
	if APIService.offline_mode and APIService.selected_mode == "timed":
		_timed_match_started = true
		_status.text = tr("OFFLINE_TIMED_STATUS")
	elif APIService.offline_mode and APIService.selected_mode == "versus":
		APIService.selected_mode = "classic"
		_status.text = tr("OFFLINE_VERSUS_UNAVAILABLE")
	elif APIService.selected_mode == "timed":
		APIService.start_timed_match(SafeText.text(dto.get("id"), ""), time_limit_seconds)
	elif APIService.selected_mode == "versus":
		_progress_label.visible = true
		_opponent_progress.visible = true
		if not APIService.access_token.is_empty():
			APIService.load_current_user()
		APIService.load_open_versus_matches()
	elif APIService.selected_mode == "classic" and not APIService.access_token.is_empty():
		APIService.start_classic_match(SafeText.text(dto.get("id"), ""))
	_update_timer()
	_update_board_size()


func _build_case_grid(dto: Dictionary) -> void:
	for child in _grid.get_children():
		child.queue_free()
	cells.clear()
	var rows := maxi(1, SafeText.integer(dto.get("rows"), 1))
	var columns := maxi(1, SafeText.integer(dto.get("columns"), 1))
	_grid.columns = columns
	_board_aspect.ratio = float(columns) / float(rows)
	var cells_by_coordinate: Dictionary = {}
	var occupiable_by_coordinate: Dictionary = {}
	for cell_data: Variant in dto.get("cells", []):
		if not cell_data is Dictionary:
			continue
		var key := _coordinate_key(
			SafeText.integer(cell_data.get("x"), 0) - _api_x_offset,
			SafeText.integer(cell_data.get("y"), 0) - _api_y_offset
		)
		cells_by_coordinate[key] = cell_data
		occupiable_by_coordinate[key] = bool(cell_data.get("occupable", false))
	_position_state.configure(SafeText.text(dto.get("id"), ""), rows, columns, occupiable_by_coordinate)
	var room_names := _room_names_by_coordinate(cells_by_coordinate, rows, columns)
	var walls_by_coordinate := _wall_sides_by_coordinate(dto.get("walls", []), rows, columns)
	var objects_by_coordinate := _objects_by_coordinate(dto.get("objects", []), cells_by_coordinate)
	for y in range(rows):
		for x in range(columns):
			var key := _coordinate_key(x, y)
			if not cells_by_coordinate.has(key):
				continue
			var cell_dto: Dictionary = cells_by_coordinate[key]
			var occupable: bool = bool(cell_dto.get("occupable", false))
			var cell := DeathDokuBoardCell.new()
			cell.board = self
			var visual_data: Variant = cell_dto.get("visual", {})
			var visual: Dictionary = visual_data.duplicate() if visual_data is Dictionary else {}
			if not visual.has("floorId"):
				visual["floorId"] = _default_floor_id
			var room_id := SafeText.text(cell_dto.get("roomId"), "")
			if room_id.is_empty() and SafeText.text(cell_dto.get("type"), "") == "ROOM":
				var legacy_name := SafeText.text(cell_dto.get("name"), "")
				if not legacy_name.is_empty():
					room_id = "legacy:" + legacy_name
			var object_info: Dictionary = objects_by_coordinate.get(key, {})
			var object_texture: Texture2D = null
			var object_visual_id := SafeText.text(object_info.get("visualId"), "")
			if not object_visual_id.is_empty():
				object_texture = VISUAL_CATALOG.texture_for(object_visual_id)
			if object_texture == null:
				object_texture = VISUAL_CATALOG.texture_for(SafeText.text(visual.get("obstacleId"), ""))
			var wall_sides: Array[String] = []
			for wall_side: Variant in walls_by_coordinate.get(key, []):
				wall_sides.append(str(wall_side))
			cell.configure(
				x, y, occupable, SafeText.text(cell_dto.get("name"), ""), visual,
				room_id, SafeText.text(room_names.get(key), ""), wall_sides,
				SafeText.text(object_info.get("label"), ""), object_texture
			)
			cell.object_ids = object_info.get("ids", [])
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cell.pressed.connect(_on_cell_pressed.bind(cell))
			_grid.add_child(cell)
			cells.append(cell)
	if cells.is_empty():
		_status.text = tr("BOARD_EMPTY_GRID")
	else:
		_sync_position_views()
	_update_board_size()


func _room_names_by_coordinate(cells_by_coordinate: Dictionary, rows: int, columns: int) -> Dictionary:
	var result: Dictionary = {}
	var seen: Dictionary = {}
	for y in range(rows):
		for x in range(columns):
			var key := _coordinate_key(x, y)
			if not cells_by_coordinate.has(key):
				continue
			var dto: Dictionary = cells_by_coordinate[key]
			if SafeText.text(dto.get("type"), "") != "ROOM":
				continue
			var room_id := SafeText.text(dto.get("roomId"), "")
			if room_id.is_empty():
				var legacy_name := SafeText.text(dto.get("name"), "")
				if not legacy_name.is_empty():
					room_id = "legacy:" + legacy_name
			var room_name := SafeText.text(dto.get("name"), "")
			if not room_id.is_empty() and not room_name.is_empty() and not seen.has(room_id):
				result[key] = room_name
				seen[room_id] = true
	return result


func _objects_by_coordinate(objects_value: Variant, cells_by_coordinate: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	if not objects_value is Array:
		return result
	for object_value: Variant in objects_value:
		if not object_value is Dictionary or not object_value.get("cells") is Array:
			continue
		var object_dto: Dictionary = object_value
		var object_cells: Array = object_dto.get("cells", [])
		var valid_keys: Array[String] = []
		for coordinate: Variant in object_cells:
			if not coordinate is Dictionary:
				continue
			var x := SafeText.integer(coordinate.get("x"), -1) - _api_x_offset
			var y := SafeText.integer(coordinate.get("y"), -1) - _api_y_offset
			var key := _coordinate_key(x, y)
			if cells_by_coordinate.has(key) and not valid_keys.has(key):
				valid_keys.append(key)
		if valid_keys.is_empty():
			continue
		var label := SafeText.text(object_dto.get("name"), SafeText.text(object_dto.get("type"), tr("BOARD_OBJECT")))
		var visual_id := ""
		for key: String in valid_keys:
			var cell_dto: Dictionary = cells_by_coordinate[key]
			var visual: Variant = cell_dto.get("visual", {})
			if visual is Dictionary:
				visual_id = SafeText.text(visual.get("obstacleId"), "")
			if not visual_id.is_empty():
				break
		var object_id := SafeText.text(object_dto.get("id"), "")
		var anchor_key: String = valid_keys[0]
		for key: String in valid_keys:
			var info: Dictionary = result.get(key, {"ids": [], "labels": [], "visualId": ""})
			if not object_id.is_empty() and not info["ids"].has(object_id):
				info["ids"].append(object_id)
			if key == anchor_key and SafeText.text(info.get("visualId"), "").is_empty():
				info["visualId"] = visual_id
			if key == anchor_key:
				info["labels"].append(label)
				info["label"] = " · ".join(info["labels"])
			result[key] = info
	return result


func _wall_sides_by_coordinate(walls_value: Variant, rows: int, columns: int) -> Dictionary:
	var result: Dictionary = {}
	var seen_edges: Dictionary = {}
	if not walls_value is Array:
		return result
	for wall_value: Variant in walls_value:
		if not wall_value is Dictionary:
			continue
		var wall: Dictionary = wall_value
		var x := SafeText.integer(wall.get("x"), -1) - _api_x_offset
		var y := SafeText.integer(wall.get("y"), -1) - _api_y_offset
		var side := SafeText.text(wall.get("side"), "").to_upper()
		if x < 0 or x >= columns or y < 0 or y >= rows or side not in ["NORTH", "EAST", "SOUTH", "WEST"]:
			continue
		var edge_key := ""
		match side:
			"NORTH": edge_key = "H:%d:%d" % [x, y]
			"SOUTH": edge_key = "H:%d:%d" % [x, y + 1]
			"WEST": edge_key = "V:%d:%d" % [x, y]
			"EAST": edge_key = "V:%d:%d" % [x + 1, y]
		if seen_edges.has(edge_key):
			continue
		seen_edges[edge_key] = true
		var key := _coordinate_key(x, y)
		var sides: Array[String] = []
		for existing_side: Variant in result.get(key, []):
			sides.append(str(existing_side))
		if not sides.has(side):
			sides.append(side)
		result[key] = sides
	return result


func _validate_case_dto(dto: Dictionary) -> bool:
	var rows_value: Variant = dto.get("rows")
	var columns_value: Variant = dto.get("columns")
	if not _is_positive_integer(rows_value) or not _is_positive_integer(columns_value):
		return false
	var rows := int(rows_value)
	var columns := int(columns_value)
	var cell_dtos: Variant = dto.get("cells")
	var character_dtos: Variant = dto.get("characters")
	var clue_dtos: Variant = dto.get("clues")
	if (
		not cell_dtos is Array
		or not character_dtos is Array
		or character_dtos.is_empty()
		or not clue_dtos is Array
	):
		return false
	var cells_array: Array = cell_dtos
	var characters_array: Array = character_dtos
	if not _validate_case_cells(cells_array, rows, columns):
		return false
	return _validate_case_characters(characters_array)


func _validate_case_cells(cell_dtos: Array, rows: int, columns: int) -> bool:
	if cell_dtos.size() != rows * columns:
		return false
	var min_x := columns
	var min_y := rows
	var max_x := -1
	var max_y := -1
	for cell_dto: Variant in cell_dtos:
		if (
			not cell_dto is Dictionary
			or not _is_integer_value(cell_dto.get("x"))
			or not _is_integer_value(cell_dto.get("y"))
			or typeof(cell_dto.get("occupable")) != TYPE_BOOL
		):
			return false
		var x := int(cell_dto["x"])
		var y := int(cell_dto["y"])
		min_x = mini(min_x, x)
		min_y = mini(min_y, y)
		max_x = maxi(max_x, x)
		max_y = maxi(max_y, y)

	_api_x_offset = 0 if min_x == 0 else 1 if min_x == 1 else -1
	_api_y_offset = 0 if min_y == 0 else 1 if min_y == 1 else -1
	if (
		_api_x_offset < 0
		or _api_y_offset < 0
		or max_x - _api_x_offset != columns - 1
		or max_y - _api_y_offset != rows - 1
	):
		return false

	var coordinates: Dictionary = {}
	for cell_dto: Dictionary in cell_dtos:
		var x := int(cell_dto["x"]) - _api_x_offset
		var y := int(cell_dto["y"]) - _api_y_offset
		if x < 0 or x >= columns or y < 0 or y >= rows:
			return false
		var key := _coordinate_key(x, y)
		if coordinates.has(key):
			return false
		coordinates[key] = true
	return coordinates.size() == rows * columns


func _validate_case_characters(character_dtos: Array) -> bool:
	var character_ids: Dictionary = {}
	for character_dto: Variant in character_dtos:
		if not character_dto is Dictionary:
			return false
		var character_id := SafeText.text(character_dto.get("id"), "")
		if character_id.is_empty() or SafeText.text(character_dto.get("name"), "").is_empty():
			return false
		if character_ids.has(character_id):
			return false
		character_ids[character_id] = true
	return true


func _is_positive_integer(value: Variant) -> bool:
	return _is_integer_value(value) and int(value) > 0


func _is_integer_value(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_INT
		or (typeof(value) == TYPE_FLOAT and float(value) == floorf(float(value)))
	)


func _build_character_cards(character_dtos: Variant) -> void:
	for child in _characters.get_children():
		child.queue_free()
	if not character_dtos is Array:
		_status.text = tr("BOARD_INVALID_CHARACTERS")
		return
	for character_dto: Variant in character_dtos:
		if not character_dto is Dictionary:
			continue
		var card := CHARACTER_CARD_SCENE.instantiate() as DeathDokuCharacterCard
		card.setup(character_dto)
		card.pressed.connect(_on_character_card_pressed.bind(card))
		_characters.add_child(card)
		card.set_selected(SafeText.text(selected_character.get("id"), "") == SafeText.text(character_dto.get("id"), ""))


func _build_clues(clue_dtos: Variant) -> void:
	_clue_data = clue_dtos.duplicate(true) if clue_dtos is Array else []
	_render_clues()


func _on_character_card_pressed(card: DeathDokuCharacterCard) -> void:
	if SafeText.text(selected_character.get("id"), "") == SafeText.text(card.character_data.get("id"), ""):
		selected_character.clear()
	else:
		selected_character = card.character_data.duplicate(true)
	for child in _characters.get_children():
		if child is DeathDokuCharacterCard:
			child.set_selected(child == card and not selected_character.is_empty())
	_render_clues()
	_status.text = tr("BOARD_CHARACTER_SELECTED") if not selected_character.is_empty() else tr("BOARD_READY")


func _render_clues() -> void:
	for child in _clues.get_children():
		child.queue_free()
	var visible_count := 0
	var selected_id := SafeText.text(selected_character.get("id"), "")
	for clue_value: Variant in _clue_data:
		if not clue_value is Dictionary:
			continue
		var clue: Dictionary = clue_value
		var scope := SafeText.text(clue.get("scope"), "GENERAL").to_upper()
		var character_id := SafeText.text(clue.get("characterId"), "")
		var is_general := scope != "CHARACTER" or character_id.is_empty()
		if not is_general and character_id != selected_id:
			continue
		var clue_text := SafeText.text(clue.get("text"), "")
		if clue_text.is_empty():
			continue
		var clue_label := Label.new()
		var prefix := tr("BOARD_CLUE_GENERAL") if is_general else _character_name_for_id(character_id)
		clue_label.text = "%s · %s" % [prefix, clue_text]
		clue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_clues.add_child(clue_label)
		visible_count += 1
	for hint: Dictionary in _hint_history:
		var hint_label := Label.new()
		hint_label.text = "%s %d · %s" % [tr("BOARD_HINT_LEVEL"), int(hint.get("level", 0)), SafeText.text(hint.get("text"), "")]
		hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_clues.add_child(hint_label)
		visible_count += 1
	if visible_count == 0:
		var empty_label := Label.new()
		empty_label.text = tr("BOARD_NO_CLUES")
		_clues.add_child(empty_label)


func _character_name_for_id(character_id: String) -> String:
	var character_value: Variant = null
	for value: Variant in case_data.get("characters", []):
		if value is Dictionary and SafeText.text(value.get("id"), "") == character_id:
			character_value = value
			break
	if character_value is Dictionary:
		return SafeText.text(character_value.get("name"), tr("CHARACTER_UNKNOWN"))
	return tr("BOARD_CLUE_CHARACTER")


func assign_character(
	cell: DeathDokuBoardCell, character: Dictionary, portrait: Texture2D = null
	) -> bool:
	if not cell.occupable or note_mode:
		if note_mode:
			_status.text = tr("BOARD_DISABLE_NOTES_FOR_DROP")
		return false
	var dragged_character_id := SafeText.text(character.get("id"), "")
	if dragged_character_id.is_empty():
		_status.text = tr("BOARD_CHARACTER_ID_MISSING")
		return false
	if not _position_state.place(dragged_character_id, cell.cell_x, cell.cell_y):
		_status.text = tr("BOARD_CELL_OCCUPIED")
		return false
	var character_name := SafeText.text(character.get("name"), tr("CHARACTER_UNKNOWN"))
	var character_portrait := (
		portrait
		if portrait != null
		else DeathDokuCharacterCard.portrait_for(
			dragged_character_id,
			SafeText.text(character.get("texturePath"), SafeText.text(character.get("texture_path"), "")),
			SafeText.text(character.get("visualId"), "")
		)
	)
	_sync_position_views()
	cell.set_character(dragged_character_id, character_name, character_portrait)
	_animate_cell(cell, GOLD)
	_send_versus_progress()
	return true


func can_place_character(cell: DeathDokuBoardCell, character_id: String) -> bool:
	return not note_mode and _position_state.can_place(character_id, cell.cell_x, cell.cell_y)


func _on_cell_pressed(cell: DeathDokuBoardCell) -> void:
	selected_cell = cell
	if note_mode:
		var candidate_text := _notes_input.text.strip_edges()
		if candidate_text.is_empty():
			_status.text = tr("BOARD_ENTER_CANDIDATE")
			return
		cell.candidates = candidate_text
		cell.text = candidate_text
		_animate_cell(cell, GOLD)
		return
	if not selected_character.is_empty():
		assign_character(cell, selected_character)
		return
	if not cell.character_id.is_empty():
		_position_state.remove_at(cell.cell_x, cell.cell_y)
		cell.clear_character()
		_send_versus_progress()


func _sync_position_views() -> void:
	for cell in cells:
		cell.clear_character()
	var payload: Dictionary = _position_state.export_payload()
	for position: Dictionary in payload.get("positions", []):
		var character_id := SafeText.text(position.get("characterId"), "")
		var target := _cell_at(int(position.get("x", -1)), int(position.get("y", -1)))
		if target == null:
			continue
		var character := _character_by_id(character_id)
		if character.is_empty():
			continue
		target.set_character(
			character_id,
			SafeText.text(character.get("name"), tr("CHARACTER_UNKNOWN")),
			DeathDokuCharacterCard.portrait_for(
				character_id,
				SafeText.text(character.get("texturePath"), SafeText.text(character.get("texture_path"), "")),
				SafeText.text(character.get("visualId"), "")
			)
		)


func _cell_at(x: int, y: int) -> DeathDokuBoardCell:
	for cell in cells:
		if cell.cell_x == x and cell.cell_y == y:
			return cell
	return null


func _character_by_id(character_id: String) -> Dictionary:
	for value: Variant in case_data.get("characters", []):
		if value is Dictionary and SafeText.text(value.get("id"), "") == character_id:
			return value
	return {}


func _validate_solution() -> void:
	if _session_ended or case_data.is_empty() or _request_started:
		return
	_request_started = true
	_status.text = tr("BOARD_CHECKING")
	if APIService.selected_mode == "versus":
		if versus_match_id.is_empty():
			_request_started = false
			_status.text = tr("BOARD_WAITING_FOR_MATCH")
			return
		APIService.submit_versus_solution(versus_match_id, _solution_payload())
	elif APIService.selected_mode == "classic":
		if APIService.classic_match_id.is_empty():
			_request_started = false
			_status.text = tr("BOARD_WAITING_FOR_MATCH")
			return
		classic_attempt_id = APIService.submit_classic_attempt(
			APIService.classic_match_id, _positions_for_api(), classic_attempt_id
		)
	else:
		APIService.validate_case(SafeText.text(case_data.get("id"), ""), _positions_for_api())


func _on_case_validated(result: Dictionary) -> void:
	if _session_ended:
		return
	_request_started = false
	if bool(result.get("valid", false)) and bool(result.get("killerFound", false)):
		if APIService.selected_mode == "timed":
			_finish_timed_match(true)
		else:
			_show_result(true, result)
	elif bool(result.get("valid", false)):
		_status.text = tr("BOARD_VALID_BUT_KILLER_MISSING")
	else:
		_status.text = (
			"%s (%d/%d)"
			% [
				tr("BOARD_NOT_SOLVED"),
				SafeText.integer(result.get("correctCount"), 0),
				SafeText.integer(result.get("total"), positions.size())
			]
		)
		for cell in cells:
			if not cell.character_id.is_empty():
				_animate_cell(cell, ACCENT_RED)


func _on_classic_match_created(match_data: Dictionary) -> void:
	if _session_ended:
		return
	APIService.classic_match_id = SafeText.text(match_data.get("matchId"), "")
	if APIService.classic_match_id.is_empty():
		_status.text = tr("BOARD_CASE_INVALID")
		return
	_status.text = tr("BOARD_READY")


func _on_classic_attempt_finished(result: Dictionary) -> void:
	if _session_ended:
		return
	_request_started = false
	var valid := bool(result.get("valid", false))
	var status := SafeText.text(result.get("status"), "")
	if valid and status.to_upper() == "FINISHED":
		_show_result(true, {
				"timeSeconds": elapsed_seconds,
				"xpDelta": SafeText.integer(result.get("xpDelta"), 0)
		})
		classic_attempt_id = ""
		return
	classic_attempt_id = ""
	if not valid:
		_status.text = tr("BOARD_NOT_SOLVED")
		for cell in cells:
				if not cell.character_id.is_empty():
					_animate_cell(cell, ACCENT_RED)
	else:
		_status.text = tr("BOARD_READY")


func _request_hint() -> void:
	if _session_ended or case_data.is_empty():
		return
	APIService.request_case_hint(SafeText.text(case_data.get("id"), ""), hint_level)
	hint_level += 1


func _on_hint_received(hint: Dictionary) -> void:
	if _session_ended:
		return
	var hint_text := SafeText.text(hint.get("text"), "")
	var level := SafeText.integer(hint.get("level"), maxi(1, hint_level - 1))
	if not hint_text.is_empty():
		var exists := false
		for current: Dictionary in _hint_history:
			if int(current.get("level", 0)) == level:
				exists = true
				break
		if not exists:
			_hint_history.append({"level": level, "text": hint_text})
		_hint_history.sort_custom(func(left: Dictionary, right: Dictionary): return int(left.get("level", 0)) < int(right.get("level", 0)))
		_render_clues()
	_status.text = hint_text if not hint_text.is_empty() else tr("BOARD_HINT_READY")
	UIManager.show_toast(tr("BOARD_HINT_READY"), "hint")


func _apply_category_background(category: String, background_id: String = "") -> void:
	var normalized_category := category.to_upper()
	var background_path := str(CATEGORY_BACKGROUNDS.get(normalized_category, ""))
	var background_texture := VISUAL_CATALOG.background_for(background_id)
	if background_texture == null and not background_path.is_empty():
		if ResourceLoader.exists(background_path):
			background_texture = load(background_path) as Texture2D
	_background_image.texture = background_texture
	_background_tint.color = Color(
		CATEGORY_TINTS.get(normalized_category, Color("#1E1E24")),
		0.62 if background_texture != null else 1.0
	)


func _on_timed_match_created(match_data: Dictionary) -> void:
	if _session_ended:
		return
	timed_match_id = SafeText.text(match_data.get("matchId"), "")
	if timed_match_id.is_empty():
		APIService.api_error.emit(0, "La partida contrarreloj no devolvió matchId.")
		return
	_timed_match_started = true
	var started_at := SafeText.text(match_data.get("startedAt"), "")
	var deadline := SafeText.text(match_data.get("deadline"), "")
	if not started_at.is_empty() and not deadline.is_empty():
		var started_unix := Time.get_unix_time_from_datetime_string(started_at)
		_timed_deadline_unix = Time.get_unix_time_from_datetime_string(deadline)
		if started_unix > 0 and _timed_deadline_unix > started_unix:
			_server_clock_offset = float(started_unix - Time.get_unix_time_from_system())
	_status.text = tr("BOARD_TIMED_STARTED")


func _finish_timed_match(won: bool) -> void:
	if _session_ended:
		return
	if APIService.offline_mode:
		_show_result(won, {"timeSeconds": elapsed_seconds, "bonus": 0, "xpDelta": 0})
		return
	if timed_match_id.is_empty():
		_show_result(won, {"timeSeconds": elapsed_seconds, "bonus": 0, "xpDelta": 0})
		return
	_result_open = true
	APIService.finish_timed_match(timed_match_id, _solution_payload())


func _on_timed_match_finished(result: Dictionary) -> void:
	if _session_ended:
		return
	_show_result(bool(result.get("won", false)), result)


func _on_open_matches_loaded(matches: Array) -> void:
	if _session_ended:
		return
	var own_match_is_waiting := false
	for match_dto: Variant in matches:
		if not match_dto is Dictionary:
			continue
		var candidate_id := SafeText.text(match_dto.get("matchId"), "")
		var candidate_case_id := SafeText.text(match_dto.get("caseId"), "")
		if candidate_id == versus_match_id and not candidate_id.is_empty():
			own_match_is_waiting = true
			continue
		if candidate_id.is_empty():
			continue
		if (
			not candidate_case_id.is_empty()
			and candidate_case_id != SafeText.text(case_data.get("id"), "")
		):
			continue
		APIService.join_versus_match(candidate_id)
		_status.text = tr("BOARD_JOINING_MATCH")
		return
	if versus_match_id.is_empty():
		APIService.create_versus_match(SafeText.text(case_data.get("id"), ""))
		_status.text = tr("BOARD_CREATING_MATCH")
	elif _versus_waiting:
		if own_match_is_waiting:
			_status.text = tr("BOARD_WAITING_FOR_OPPONENT")
		else:
			_versus_waiting = false
			_status.text = tr("BOARD_VERSUS_READY")
			APIService.load_versus_progress(versus_match_id)


func _on_versus_match_ready(match_data: Dictionary) -> void:
	if _session_ended:
		return
	versus_match_id = SafeText.text(match_data.get("matchId"), versus_match_id)
	_versus_waiting = SafeText.text(match_data.get("status"), "").to_upper() == "WAITING"
	if _versus_waiting:
		_status.text = tr("BOARD_WAITING_FOR_OPPONENT")
	else:
		_status.text = tr("BOARD_VERSUS_READY")
		_send_versus_progress()


func _send_versus_progress() -> void:
	if _session_ended or APIService.selected_mode != "versus" or versus_match_id.is_empty():
		return
	var occupable_cells := 0
	for cell in cells:
		if cell.occupable:
			occupable_cells += 1
	var progress := float(positions.size()) / float(maxi(1, occupable_cells))
	APIService.update_versus_progress(versus_match_id, progress)


func _on_versus_progress_received(progress: Dictionary) -> void:
	if _session_ended:
		return
	_opponent_progress.value = clampf(SafeText.number(progress.get("rival"), 0.0), 0.0, 1.0)
	_progress_label.text = (
		"%s: %d%%" % [tr("BOARD_RIVAL_PROGRESS"), roundi(_opponent_progress.value * 100.0)]
	)
	if SafeText.number(progress.get("me"), 0.0) > 0.0:
		_status.text = (
			"%s: %d%%"
			% [tr("BOARD_MY_PROGRESS"), roundi(SafeText.number(progress.get("me"), 0.0) * 100.0)]
		)


func _on_versus_result_received(result: Dictionary) -> void:
	if _session_ended:
		return
	_request_started = false
	_show_result(
		SafeText.text(result.get("winnerId"), "") == SafeText.text(result.get("userId"), ""),
		result
	)


func _on_api_error(status_code: int, message: String) -> void:
	if message.strip_edges() == "NOT_IMPLEMENTED":
		return
	_request_started = false
	_status.text = message
	if status_code == 401:
		_status.text = tr("ERROR_SESSION_EXPIRED")
	if APIService.selected_mode == "timed" and _result_open and not _result_dialog_shown:
		_show_result(false, {"timeSeconds": elapsed_seconds, "xpDelta": 0})


## M2 stubs keep a neutral state instead of painting an error.
func _on_feature_unavailable(_feature: String) -> void:
	_request_started = false
	if is_instance_valid(_status):
		_status.text = tr("UI_NOT_AVAILABLE")


## Logout: freeze timers and polling, forget the local match and never send
## another request for the previous player. The case stays visible.
func _on_logged_out() -> void:
	_session_ended = true
	_request_started = false
	_versus_waiting = false
	_poll_elapsed = 0.0
	timed_match_id = ""
	APIService.classic_match_id = ""
	classic_attempt_id = ""
	versus_match_id = ""
	_timed_match_started = false
	_opponent_progress.value = 0.0
	_opponent_progress.visible = false
	_progress_label.visible = false
	if is_instance_valid(_status):
		_status.text = tr("ERROR_SESSION_EXPIRED")


func _show_result(won: bool, result: Dictionary) -> void:
	if _result_dialog_shown:
		return
	_result_open = true
	_result_dialog_shown = true
	var winner_id := SafeText.text(result.get("winnerId"), "")
	if not winner_id.is_empty() and not APIService.current_user_id.is_empty():
		won = winner_id == APIService.current_user_id
	var dialog := AcceptDialog.new()
	dialog.title = tr("BOARD_CASE_CLEARED") if won else tr("BOARD_NOT_SOLVED")
	dialog.dialog_text = (
		"%s\n%s: %d\n%s: %d"
		% [
			tr("BOARD_RESULT_WIN") if won else tr("BOARD_RESULT_LOSS"),
			tr("BOARD_TIME"),
			SafeText.integer(result.get("timeSeconds"), elapsed_seconds),
			tr("BOARD_XP_BONUS"),
			SafeText.integer(result.get("xpDelta"), SafeText.integer(result.get("bonus"), 0))
		]
	)
	add_child(dialog)
	dialog.confirmed.connect(func(): dialog.queue_free())
	dialog.popup_centered()
	UIManager.show_toast(
		tr("BOARD_RESULT_WIN") if won else tr("BOARD_RESULT_LOSS"), "success" if won else "error"
	)


func _update_timer() -> void:
	if not is_instance_valid(_timer_label):
		return
	var displayed_seconds := (
		_remaining_seconds() if APIService.selected_mode == "timed" else elapsed_seconds
	)
	_timer_label.text = "%02d:%02d" % [int(displayed_seconds / 60), displayed_seconds % 60]


func _remaining_seconds() -> int:
	if _timed_deadline_unix > 0:
		var estimated_server_time := Time.get_unix_time_from_system() + _server_clock_offset
		return maxi(0, _timed_deadline_unix - int(estimated_server_time))
	return maxi(0, time_limit_seconds - elapsed_seconds)


func _animate_cell(cell: Control, color: Color) -> void:
	var tween := create_tween()
	tween.tween_property(cell, "modulate", color, 0.12)
	tween.tween_property(cell, "modulate", Color.WHITE, 0.32)


func _coordinate_key(x: int, y: int) -> String:
	return "%d:%d" % [x, y]


func _positions_for_api() -> Array[Dictionary]:
	var api_positions: Array[Dictionary] = []
	for position: Dictionary in positions:
		api_positions.append(
			{
				"characterId": str(position["characterId"]),
				"x": int(position["x"]) + _api_x_offset,
				"y": int(position["y"]) + _api_y_offset
			}
		)
	return api_positions


func _solution_payload() -> Dictionary:
	return {"positions": _positions_for_api()}


func _leave_board() -> void:
	get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color("#494951")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _section_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", GOLD)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color("#E6E3DD"))
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_stylebox_override("normal", _stylebox(PANEL, Color("#494951")))
	button.add_theme_stylebox_override("hover", _stylebox(Color("#383840"), GOLD))
	button.add_theme_stylebox_override("pressed", _stylebox(Color("#45434A"), GOLD))
	button.pivot_offset = Vector2(70, 23)
	UIManager.bind_hover(button)
	return button


func _stylebox(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.20)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style
