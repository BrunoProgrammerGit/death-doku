class_name DeathDokuBoardCell
extends PanelContainer

## M1: minimal board cell used by GameBoard.gd.
## Drag & drop (_can_drop_data/_drop_data) is intentionally left for M6.

signal pressed

const FLOOR_COLOR := Color("#232329")
const BLOCKED_COLOR := Color("#17171B")
const BORDER_COLOR := Color("#494951")
const GOLD := Color("#F39C12")
const MUTED := Color("#D0CFD4")

var board: Node = null
var cell_x: int = 0
var cell_y: int = 0
var occupable: bool = false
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
var _character_name: String = ""
var _visual: Dictionary = {}
var _portrait: TextureRect
var _name_label: Label
var _note_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_ui()
	_apply_state()


func configure(
	x: int,
	y: int,
	cell_occupable: bool,
	display_name: String,
	visual: Dictionary
) -> void:
	cell_x = x
	cell_y = y
	occupable = cell_occupable
	_display_name = display_name
	_visual = visual.duplicate(true)
	if is_node_ready():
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
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	add_child(margin)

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
	var label_text := _character_name if not _character_name.is_empty() else _display_name
	_name_label.text = label_text
	_name_label.visible = not label_text.is_empty()
	_refresh_note()
	_apply_style()
	tooltip_text = _display_name


func _refresh_note() -> void:
	if not is_instance_valid(_note_label):
		return
	var note := _text if not _text.is_empty() else _candidates
	_note_label.text = note
	_note_label.visible = not note.is_empty()


func _apply_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = FLOOR_COLOR if occupable else BLOCKED_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			pressed.emit()
			accept_event()
