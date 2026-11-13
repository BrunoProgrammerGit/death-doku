class_name DeathDokuCharacterCard extends Button

const DEFAULT_PORTRAIT: Texture2D = preload("res://assets/characters/default_character.svg")
const DEFAULT_PORTRAIT_PNG := "res://assets/characters/default_suspect.png"
const GOLD := Color("#F39C12")
const CRIMSON := Color("#E74C3C")
const PANEL := Color("#2A2A32")
const VISUAL_CATALOG := preload("res://data/case_visual_catalog.gd")
const SafeText := preload("res://core/SafeText.gd")

var character_data: Dictionary = {}
var _selected: bool = false

@onready var portrait: TextureRect = $Margin/Content/Portrait
@onready var name_label: Label = $Margin/Content/Details/Name
@onready var role_label: Label = $Margin/Content/Details/Role


func _ready() -> void:
	flat = true
	custom_minimum_size.y = 58
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	pivot_offset = size / 2.0
	tooltip_text = ""
	$Margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Details/Name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin/Content/Details/Role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("normal", _style(PANEL, Color("#494951")))
	add_theme_stylebox_override("hover", _style(Color("#383840"), GOLD))
	add_theme_stylebox_override("pressed", _style(Color("#45434A"), GOLD))
	UIManager.bind_hover(self)
	if not character_data.is_empty():
		_apply_character_data()
	set_selected(_selected)


func setup(dto: Dictionary) -> void:
	character_data = dto.duplicate(true)
	if is_node_ready():
		_apply_character_data()
	set_selected(_selected)


func set_selected(selected: bool) -> void:
	_selected = selected
	if is_node_ready():
		self_modulate = Color("#F39C12") if _selected else Color.WHITE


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
	role_label.text = tr("CHARACTER_VICTIM") if role == "VICTIM" else tr("CHARACTER_SUSPECT")
	role_label.add_theme_color_override(
		"font_color", CRIMSON if role == "VICTIM" else Color("#D0CFD4")
	)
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
	var preview := TextureRect.new()
	preview.texture = portrait.texture
	preview.custom_minimum_size = Vector2(56, 56)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	set_drag_preview(preview)
	return {
		"kind": "character",
		"character": character_data.duplicate(true),
		"portrait": portrait.texture
	}


func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.22)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
