class_name DeathDokuBoardCell
extends PanelContainer

## Board cell presentation and drop target used by GameBoard.gd.

signal pressed

const FLOOR_COLOR := Color("#F3EFE6")
const INK := Color("#1E1815")
const MUTED := Color("#6E6259")
const VISUAL_CATALOG := preload("res://data/case_visual_catalog.gd")
const GRID_OVERLAY_SCRIPT := preload("res://scenes/board/BoardCellGridOverlay.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")

var board: Node = null
var cell_x: int = 0
var cell_y: int = 0
var occupable: bool = false
var room_id: String = ""
var room_palette_index: int = -1
var wall_sides: Array[String] = []
var object_ids: Array = []
var character_id: String = ""
var empty_marked: bool = false
var candidates: String:
	get:
		return _candidates
	set(value):
		_candidates = value
		_refresh_candidate_marks()

var _candidates: String = ""
var _display_name: String = ""
var _room_label: String = ""
var _object_label: String = ""
var _character_name: String = ""
var _visual: Dictionary = {}
var _floor_texture: TextureRect
var _object_visual: TextureRect
var _grid_overlay: Control
var _object_name_label: Label
var _room_name_label: Label
var _cell_content: Control
var _object_texture: Texture2D
var _character_badge: PanelContainer
var _character_initial: Label
var _candidate_grid: GridContainer
var _empty_mark_label: Label
var _tutorial_check_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_ui()
	_apply_visuals(_object_texture)
	_apply_state()
	_update_grid_overlay()
	resized.connect(_update_candidate_layout)


func configure(
	x: int,
	y: int,
	cell_occupable: bool,
	display_name: String,
	visual: Dictionary,
	cell_room_id: String = "",
	room_label: String = "",
	cell_walls: Array[String] = [],
	object_label: String = "",
	object_texture: Texture2D = null,
	palette_index: int = -1
) -> void:
	cell_x = x
	cell_y = y
	occupable = cell_occupable
	_display_name = display_name
	room_id = cell_room_id
	room_palette_index = palette_index
	_room_label = room_label
	wall_sides = cell_walls.duplicate()
	_object_label = object_label
	_object_texture = object_texture
	_visual = visual.duplicate(true)
	if is_node_ready():
		_apply_visuals(_object_texture)
		_apply_state()
		_update_grid_overlay()


func set_character(character_id_value: String, character_name: String) -> void:
	character_id = character_id_value
	_character_name = character_name
	_apply_state()


func clear_character() -> void:
	character_id = ""
	_character_name = ""
	set_tutorial_checked(false)
	_apply_state()


func set_tutorial_checked(checked: bool) -> void:
	if not is_instance_valid(_tutorial_check_label):
		return
	_tutorial_check_label.visible = checked


func add_candidate_mark(initial: String) -> bool:
	var mark := initial.strip_edges().substr(0, 1).to_upper()
	if not occupable or not character_id.is_empty() or mark.is_empty() or _candidates.contains(mark):
		return false
	empty_marked = false
	_candidates += mark
	_refresh_candidate_marks()
	_refresh_empty_mark()
	return true


func toggle_empty_mark() -> bool:
	if not occupable or not character_id.is_empty():
		return false
	return set_empty_mark(not empty_marked)


func set_empty_mark(marked: bool) -> bool:
	if not occupable or not character_id.is_empty():
		return false
	empty_marked = marked
	if empty_marked:
		candidates = ""
	_refresh_empty_mark()
	return true


func clear_marks() -> void:
	candidates = ""
	empty_marked = false
	_refresh_empty_mark()


func _build_ui() -> void:
	if is_instance_valid(_cell_content):
		return
	_cell_content = Control.new()
	_cell_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cell_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cell_content)
	_floor_texture = TextureRect.new()
	_floor_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_floor_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_floor_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_texture.modulate = Color(1, 1, 1, 0.78)
	_cell_content.add_child(_floor_texture)
	_object_visual = TextureRect.new()
	_object_visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_object_visual.offset_left = 2
	_object_visual.offset_top = 2
	_object_visual.offset_right = -2
	_object_visual.offset_bottom = -2
	_object_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_object_visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_object_visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_object_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_object_visual.visible = false
	_cell_content.add_child(_object_visual)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	_cell_content.add_child(margin)

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 2)
	margin.add_child(content)

	_character_badge = PanelContainer.new()
	_character_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_character_badge.custom_minimum_size = Vector2(32, 32)
	_character_badge.set_anchors_preset(Control.PRESET_CENTER)
	_character_badge.offset_left = -16
	_character_badge.offset_top = -16
	_character_badge.offset_right = 16
	_character_badge.offset_bottom = 16
	var badge_style := PIXEL_UI_STYLE.flat_panel(Color("#FFF7E5"), 0.0)
	_character_badge.add_theme_stylebox_override("panel", badge_style)
	_cell_content.add_child(_character_badge)
	_character_initial = Label.new()
	_character_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_character_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_character_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_character_initial.add_theme_font_size_override("font_size", 18)
	_character_initial.add_theme_color_override("font_color", INK)
	_character_badge.add_child(_character_initial)
	_candidate_grid = GridContainer.new()
	_candidate_grid.columns = 3
	_candidate_grid.position = Vector2(2, 2)
	_candidate_grid.size = Vector2(39, 39)
	_candidate_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_candidate_grid.z_index = 9
	_candidate_grid.add_theme_constant_override("h_separation", 0)
	_candidate_grid.add_theme_constant_override("v_separation", 0)
	_cell_content.add_child(_candidate_grid)
	_empty_mark_label = Label.new()
	_empty_mark_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_empty_mark_label.text = "X"
	_empty_mark_label.offset_left = 5
	_empty_mark_label.offset_top = 5
	_empty_mark_label.offset_right = -5
	_empty_mark_label.offset_bottom = -5
	_empty_mark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_mark_label.add_theme_font_size_override("font_size", 25)
	_empty_mark_label.add_theme_color_override("font_color", Color("#8C1D18"))
	_empty_mark_label.add_theme_color_override("font_outline_color", Color("#E03C31"))
	_empty_mark_label.add_theme_constant_override("outline_size", 2)
	_empty_mark_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_mark_label.visible = false
	_empty_mark_label.z_index = 10
	_cell_content.add_child(_empty_mark_label)
	_tutorial_check_label = Label.new()
	_tutorial_check_label.text = "✓"
	_tutorial_check_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tutorial_check_label.offset_left = -22
	_tutorial_check_label.offset_top = 1
	_tutorial_check_label.offset_right = -2
	_tutorial_check_label.offset_bottom = 22
	_tutorial_check_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_check_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_check_label.add_theme_font_size_override("font_size", 17)
	_tutorial_check_label.add_theme_color_override("font_color", Color("#2E7D32"))
	_tutorial_check_label.add_theme_color_override("font_outline_color", Color("#FFFDF7"))
	_tutorial_check_label.add_theme_constant_override("outline_size", 2)
	_tutorial_check_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_check_label.visible = false
	_tutorial_check_label.z_index = 12
	_cell_content.add_child(_tutorial_check_label)
	_object_name_label = Label.new()
	_object_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_object_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_object_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_object_name_label.add_theme_font_size_override("font_size", 9)
	_object_name_label.add_theme_color_override("font_color", MUTED)
	content.add_child(_object_name_label)
	_room_name_label = Label.new()
	_room_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_name_label.add_theme_font_size_override("font_size", 9)
	_room_name_label.add_theme_color_override("font_color", MUTED)
	content.add_child(_room_name_label)

	_grid_overlay = GRID_OVERLAY_SCRIPT.new() as Control
	_grid_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_overlay.z_index = 8
	_cell_content.add_child(_grid_overlay)


func _apply_state() -> void:
	if not is_instance_valid(_character_badge):
		return
	var trimmed_name := _character_name.strip_edges()
	_character_initial.text = trimmed_name.substr(0, 1).to_upper() if not trimmed_name.is_empty() else "?"
	_character_badge.visible = not character_id.is_empty()
	_object_name_label.text = _object_label
	_object_name_label.visible = not _object_label.is_empty() and _object_visual.texture == null
	_room_name_label.text = _room_label
	_room_name_label.visible = not _room_label.is_empty() and character_id.is_empty()
	_refresh_candidate_marks()
	_refresh_empty_mark()
	_apply_style()
	tooltip_text = _display_name
	if not _character_name.is_empty():
		tooltip_text = (tooltip_text + " · " if not tooltip_text.is_empty() else "") + _character_name
	if not _object_label.is_empty():
		tooltip_text = (tooltip_text + " · " if not tooltip_text.is_empty() else "") + _object_label


func _refresh_candidate_marks() -> void:
	if not is_instance_valid(_candidate_grid):
		return
	while _candidate_grid.get_child_count() < _candidates.length():
		var mark_label := Label.new()
		mark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark_label.add_theme_color_override("font_color", INK)
		mark_label.add_theme_color_override("font_outline_color", Color("#FFFDF7"))
		mark_label.add_theme_constant_override("outline_size", 1)
		var candidate_style := PIXEL_UI_STYLE.flat_panel(
			Color("#FFFDF7", 0.9), 0.0, Color("#2B211B"), Vector2.ZERO
		)
		candidate_style.set_border_width_all(1)
		candidate_style.shadow_size = 0
		mark_label.add_theme_stylebox_override("normal", candidate_style)
		mark_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_candidate_grid.add_child(mark_label)
	for index in _candidate_grid.get_child_count():
		var mark_label := _candidate_grid.get_child(index) as Label
		mark_label.visible = index < _candidates.length()
		if mark_label.visible:
			mark_label.text = _candidates.substr(index, 1)
	_update_candidate_layout()


func _update_candidate_layout() -> void:
	if not is_instance_valid(_candidate_grid):
		return
	var side := minf(size.x, size.y)
	if side <= 0.0:
		return
	var margin := maxf(2.0, side * 0.05)
	var grid_side := side - margin * 2.0
	var slot_side := grid_side / 3.0
	_candidate_grid.position = Vector2(margin, margin)
	_candidate_grid.size = Vector2(grid_side, grid_side)
	for child in _candidate_grid.get_children():
		var mark_label := child as Label
		mark_label.custom_minimum_size = Vector2(slot_side, slot_side)
		mark_label.add_theme_font_size_override(
			"font_size", maxi(14, roundi(side * 0.28))
		)


func _refresh_empty_mark() -> void:
	if is_instance_valid(_empty_mark_label):
		_empty_mark_label.visible = empty_marked


func _apply_style() -> void:
	var style := PIXEL_UI_STYLE.flat_panel(_room_color(), 0.0)
	add_theme_stylebox_override("panel", style)


func _update_grid_overlay() -> void:
	if is_instance_valid(_grid_overlay):
		_grid_overlay.call("set_wall_sides", wall_sides)


func _apply_visuals(object_texture: Texture2D = null) -> void:
	if not is_instance_valid(_floor_texture):
		return
	_floor_texture.texture = VISUAL_CATALOG.texture_for(str(_visual.get("floorId", "")))
	_object_visual.texture = object_texture
	_object_visual.visible = object_texture != null
	_object_name_label.text = _object_label
	_object_name_label.visible = not _object_label.is_empty() and object_texture == null
	_apply_state()


func _room_color() -> Color:
	if room_id.is_empty():
		return FLOOR_COLOR
	var palette: Array[Color] = [
		Color("#F2DFE1"), Color("#DFEAF4"), Color("#F3E9CB"),
		Color("#DFEEE2"), Color("#E7E1F2"), Color("#F0E4D7")
	]
	var palette_index := room_palette_index
	if palette_index < 0:
		palette_index = absi(room_id.hash()) % palette.size()
	var base_color := palette[palette_index % palette.size()]
	return base_color.lightened(0.025) if (cell_x + cell_y) % 2 == 0 else base_color.darkened(0.025)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not occupable or not data is Dictionary or str(data.get("kind", "")) != "character":
		return false
	var character_value: Variant = data.get("character", {})
	if not character_value is Dictionary or not is_instance_valid(board):
		return false
	return bool(board.call("can_place_character", self, str(character_value.get("id", ""))))


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(Vector2.ZERO, data):
		return
	if is_instance_valid(board):
		board.call("assign_character", self, data.get("character", {}))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			pressed.emit()
			accept_event()
