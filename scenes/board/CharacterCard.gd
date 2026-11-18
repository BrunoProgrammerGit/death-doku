class_name DeathDokuCharacterCard extends Button

const DEFAULT_PORTRAIT: Texture2D = preload("res://assets/characters/default_character.svg")
const DEFAULT_PORTRAIT_PNG := "res://assets/characters/default_suspect.png"
const INK := Color("#1E1815")
const MUTED := Color("#6E6259")
const VICTIM_NOTE := "La Víctima. Ocupa la última posición libre."
const VISUAL_CATALOG := preload("res://data/case_visual_catalog.gd")
const SafeText := preload("res://core/SafeText.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")

var character_data: Dictionary = {}
var _selected: bool = false

@onready var portrait: TextureRect = $Margin/Content/Portrait
@onready var name_label: Label = $Margin/Content/Details/Name
@onready var role_label: Label = $Margin/Content/Details/Role
@onready var clue_panel: MarginContainer = $Margin/Content/Clue
@onready var clue_label: Label = $Margin/Content/Clue/Label
@onready var victim_mark: Label = $Margin/Content/Portrait/VictimMark
@onready var victim_note_panel: MarginContainer = $Margin/Content/VictimNote
@onready var victim_note_label: Label = $Margin/Content/VictimNote/Label
var _case_clue: String = ""


func _ready() -> void:
	flat = false
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	pivot_offset = size / 2.0
	tooltip_text = ""
	add_theme_color_override("font_color", INK)
	add_theme_color_override("font_hover_color", INK)
	add_theme_color_override("font_pressed_color", INK)
	add_theme_color_override("font_hover_pressed_color", INK)
	add_theme_color_override("font_focus_color", INK)
	add_theme_color_override("font_disabled_color", MUTED)
	$Margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Details/Name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Details/Role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Clue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Clue/Label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clue_panel.clip_contents = true
	victim_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victim_note_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victim_note_panel.clip_contents = true
	victim_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("normal", _style(Color("#FAF6EC"), false))
	add_theme_stylebox_override("hover", _style(Color("#FCFAF5"), false, true))
	add_theme_stylebox_override("pressed", _style(Color("#F4D898"), true))
	add_theme_stylebox_override("focus", _style(Color("#FAF6EC"), _selected))
	clue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clue_label.add_theme_font_size_override("font_size", 13)
	clue_label.add_theme_color_override("font_color", INK)
	victim_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	victim_note_label.add_theme_font_size_override("font_size", 12)
	victim_note_label.add_theme_color_override("font_color", INK)
	name_label.add_theme_font_size_override("font_size", 14)
	var bold_font := FontVariation.new()
	bold_font.base_font = PIXEL_UI_STYLE.FONT
	bold_font.variation_embolden = 0.6
	name_label.add_theme_font_override("font", bold_font)
	role_label.add_theme_font_size_override("font_size", 12)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	name_label.add_theme_color_override("font_color", INK)
	role_label.add_theme_color_override("font_color", MUTED)
	get_node("/root/UIManager").call("bind_hover", self)
	if not character_data.is_empty():
		_apply_character_data()
	_apply_case_clue()
	set_selected(_selected)


func setup(dto: Dictionary) -> void:
	character_data = dto.duplicate(true)
	if is_node_ready():
		_apply_character_data()
		_apply_case_clue()
	set_selected(_selected)


func set_selected(selected: bool) -> void:
	_selected = selected
	if is_node_ready():
		add_theme_stylebox_override(
			"normal", _style(Color("#FAF6EC"), _selected)
		)
		add_theme_stylebox_override("focus", _style(Color("#FAF6EC"), _selected))


func set_case_clue(clue: String) -> void:
	_case_clue = clue.strip_edges()
	if is_node_ready():
		_apply_case_clue()


func _apply_case_clue() -> void:
	var victim := _is_victim()
	clue_panel.visible = not victim
	victim_note_panel.visible = victim
	victim_mark.visible = victim
	if victim:
		victim_note_label.text = VICTIM_NOTE
		return
	clue_label.text = _case_clue if not _case_clue.is_empty() else tr("BOARD_NO_CLUES")


func _apply_character_data() -> void:
	var character_id := SafeText.text(character_data.get("id"), "")
	var supplied_path := SafeText.text(
		character_data.get("texturePath"), SafeText.text(character_data.get("texture_path"), "")
	)
	var visual_id := SafeText.text(character_data.get("visualId"), "")
	portrait.texture = portrait_for(character_id, supplied_path, visual_id)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name_label.text = SafeText.text(character_data.get("name"), tr("CHARACTER_UNKNOWN"))
	var role := SafeText.text(character_data.get("role"), "SUSPECT").to_upper()
	role_label.text = tr("CHARACTER_SUSPECT") if role != "VICTIM" else tr("CHARACTER_VICTIM")
	role_label.visible = true
	tooltip_text = SafeText.text(character_data.get("description"), "")


static func portrait_for(
	character_id: String, supplied_path: String = "", visual_id: String = ""
) -> Texture2D:
	var catalog_portrait: Texture2D = VISUAL_CATALOG.texture_for(visual_id)
	if catalog_portrait != null:
		return catalog_portrait
	var texture_path := ""
	if (
		(
			supplied_path.begins_with("res://assets/characters/")
			or supplied_path.begins_with("res://Imagenes/Personajes/")
		)
		and not supplied_path.contains("..")
		and ResourceLoader.exists(supplied_path)
	):
		texture_path = supplied_path
	else:
		var safe_id := character_id.validate_filename()
		var local_path := "res://assets/characters/%s.png" % safe_id
		if not safe_id.is_empty() and ResourceLoader.exists(local_path):
			texture_path = local_path
	if not texture_path.is_empty():
		return load(texture_path) as Texture2D
	if ResourceLoader.exists(DEFAULT_PORTRAIT_PNG):
		return load(DEFAULT_PORTRAIT_PNG) as Texture2D
	return DEFAULT_PORTRAIT


func _get_drag_data(_at_position: Vector2) -> Variant:
	if character_data.is_empty():
		return null
	var preview := _create_drag_preview()
	set_drag_preview(preview)
	return {
		"kind": "character",
		"character": character_data.duplicate(true),
		"portrait": portrait.texture
	}


func _create_drag_preview() -> TextureRect:
	var preview := TextureRect.new()
	preview.texture = portrait.texture
	preview.custom_minimum_size = Vector2(56, 56)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.z_index = 4096
	preview.z_as_relative = false
	return preview


func _is_victim() -> bool:
	return (
		bool(character_data.get("is_victim", false))
		or SafeText.text(character_data.get("role"), "").to_upper() == "VICTIM"
	)


func _style(background: Color, selected: bool, hovered: bool = false) -> StyleBoxFlat:
	var style := PIXEL_UI_STYLE.flat_panel(
		Color("#F4D898") if selected else background,
		5.0,
		Color("#8C7A65"),
		Vector2(2, 2)
	)
	style.set_border_width_all(1)
	style.shadow_size = 1
	style.shadow_color = Color("#8C7A65", 0.35)
	style.anti_aliasing = false
	if hovered and not selected:
		style.bg_color = Color("#FCFAF5")
	return style
