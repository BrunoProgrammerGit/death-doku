class_name DeathDokuBoardCell
extends PanelContainer

## Board cell presentation and drop target used by GameBoard.gd.

signal pressed

const FLOOR_COLOR := Color("#232329")
const BLOCKED_COLOR := Color("#17171B")
const BORDER_COLOR := Color("#494951")
const GOLD := Color("#F39C12")
const MUTED := Color("#D0CFD4")
const VISUAL_CATALOG := preload("res://data/case_visual_catalog.gd")

var board: Node = null
var cell_x: int = 0
var cell_y: int = 0
var occupable: bool = false
var room_id: String = ""
var wall_sides: Array[String] = []
var object_ids: Array = []
var character_id: String = ""
var candidates: String:
	get:
		return _candidates
	set(value):
		_candidates = value
		_refresh_note()
var text: String:
	get:
		return _text
	set(value):
		_text = value
		_refresh_note()

var _candidates: String = ""
var _text: String = ""
var _display_name: String = ""
var _room_label: String = ""
var _object_label: String = ""
var _character_name: String = ""
var _visual: Dictionary = {}
var _floor_texture: TextureRect
var _object_visual: TextureRect
var _object_name_label: Label
var _cell_content: Control
var _object_texture: Texture2D
var _portrait: TextureRect
var _name_label: Label
var _note_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_ui()
	_apply_visuals(_object_texture)
	_apply_state()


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
	object_texture: Texture2D = null
) -> void:
	cell_x = x
	cell_y = y
	occupable = cell_occupable
	_display_name = display_name
	room_id = cell_room_id
	_room_label = room_label
	wall_sides = cell_walls.duplicate()
	_object_label = object_label
	_object_texture = object_texture
	_visual = visual.duplicate(true)
	if is_node_ready():
		_apply_visuals(_object_texture)
		_apply_state()


func set_character(
	character_id_value: String, character_name: String, portrait: Texture2D = null
) -> void:
	character_id = character_id_value
	_character_name = character_name
	if is_instance_valid(_portrait):
		_portrait.texture = portrait
		_portrait.visible = portrait != null
	_apply_state()


func clear_character() -> void:
	character_id = ""
	_character_name = ""
	_text = ""
	_candidates = ""
	if is_instance_valid(_portrait):
		_portrait.texture = null
		_portrait.visible = false
	_apply_state()


func _build_ui() -> void:
	if is_instance_valid(_name_label):
		return
	_cell_content = Control.new()
	_cell_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cell_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cell_content)
	_floor_texture = TextureRect.new()
	_floor_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_floor_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_floor_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_texture.modulate = Color(1, 1, 1, 0.48)
	_cell_content.add_child(_floor_texture)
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

	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.custom_minimum_size = Vector2(36, 36)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.visible = false
	content.add_child(_portrait)
	_object_visual = TextureRect.new()
	_object_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_object_visual.custom_minimum_size = Vector2(22, 22)
	_object_visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_object_visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_object_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_object_visual.visible = false
	content.add_child(_object_visual)
	_object_name_label = Label.new()
	_object_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_object_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_object_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_object_name_label.add_theme_font_size_override("font_size", 9)
	_object_name_label.add_theme_color_override("font_color", MUTED)
	content.add_child(_object_name_label)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.add_theme_font_size_override("font_size", 11)
	_name_label.add_theme_color_override("font_color", MUTED)
	content.add_child(_name_label)

	_note_label = Label.new()
	_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.add_theme_font_size_override("font_size", 12)
	_note_label.add_theme_color_override("font_color", GOLD)
	_note_label.visible = false
	content.add_child(_note_label)


func _apply_state() -> void:
	if not is_instance_valid(_name_label):
		return
	var label_text := _character_name if not _character_name.is_empty() else _room_label
	_name_label.text = label_text
	_name_label.visible = not label_text.is_empty()
	_object_name_label.text = _object_label
	_object_name_label.visible = not _object_label.is_empty() and _object_visual.texture == null
	_refresh_note()
	_apply_style()
	tooltip_text = _display_name
	if not _object_label.is_empty():
		tooltip_text = (tooltip_text + " · " if not tooltip_text.is_empty() else "") + _object_label


func _refresh_note() -> void:
	if not is_instance_valid(_note_label):
		return
	var note := _text if not _text.is_empty() else _candidates
	_note_label.text = note
	_note_label.visible = not note.is_empty()


func _apply_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = _room_color() if occupable and not room_id.is_empty() else FLOOR_COLOR if occupable else BLOCKED_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(1)
	for side: String in wall_sides:
		match side:
			"NORTH":
				style.border_width_top = 4
				style.border_color = Color("#A8A39A")
			"EAST":
				style.border_width_right = 4
				style.border_color = Color("#A8A39A")
			"SOUTH":
				style.border_width_bottom = 4
				style.border_color = Color("#A8A39A")
			"WEST":
				style.border_width_left = 4
				style.border_color = Color("#A8A39A")
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)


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
		Color("#292A30"), Color("#2A2927"), Color("#272B2C"),
		Color("#2C292D"), Color("#292C28"), Color("#2B2825")
	]
	return palette[absi(room_id.hash()) % palette.size()]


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
		board.call("assign_character", self, data.get("character", {}), data.get("portrait"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			pressed.emit()
			accept_event()
