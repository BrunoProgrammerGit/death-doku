class_name DeathDokuPixelUiStyle
extends RefCounted

const TEXTURE_SIZE := 48
const BORDER_SIZE := 6
const PAPER := Color("#F3EFE6")
const INK := Color("#222222")
const MUTED_INK := Color("#625E58")
const ACCENT := Color("#94652A")
const FONT: FontFile = preload("res://assets/fonts/PixelifySans.ttf")
const BACKGROUND: Texture2D = preload("res://Imagenes/Fondo.png")

static var _paper_texture: ImageTexture
static var _wood_texture: ImageTexture
static var _ui_theme: Theme


static func ui_theme() -> Theme:
	if _ui_theme != null:
		return _ui_theme
	var pixel_theme := Theme.new()
	pixel_theme.default_font = FONT
	pixel_theme.default_font_size = 16
	for control_type in ["Label"]:
		pixel_theme.set_color("font_color", control_type, INK)
		pixel_theme.set_font_size("font_size", control_type, 16)
	for control_type in ["Button", "OptionButton", "CheckButton"]:
		pixel_theme.set_color("font_color", control_type, INK)
		pixel_theme.set_color("font_hover_color", control_type, INK)
		pixel_theme.set_color("font_pressed_color", control_type, INK)
		pixel_theme.set_color("font_disabled_color", control_type, MUTED_INK)
		pixel_theme.set_font_size("font_size", control_type, 15)
		pixel_theme.set_stylebox("normal", control_type, button(Color.WHITE))
		pixel_theme.set_stylebox("hover", control_type, button(Color("#FFF0CF")))
		pixel_theme.set_stylebox("pressed", control_type, button(Color("#E8D0A2")))
		pixel_theme.set_stylebox("focus", control_type, button(Color.WHITE))
		pixel_theme.set_stylebox("disabled", control_type, button(Color("#EEE8DA")))
	pixel_theme.set_color("font_color", "LineEdit", INK)
	pixel_theme.set_color("font_placeholder_color", "LineEdit", MUTED_INK)
	pixel_theme.set_color("caret_color", "LineEdit", ACCENT)
	pixel_theme.set_font_size("font_size", "LineEdit", 15)
	pixel_theme.set_stylebox("normal", "LineEdit", paper_panel(8.0))
	pixel_theme.set_stylebox("focus", "LineEdit", paper_panel(8.0))
	pixel_theme.set_stylebox("read_only", "LineEdit", paper_panel(8.0))
	pixel_theme.set_stylebox("panel", "PanelContainer", paper_panel(10.0))
	_ui_theme = pixel_theme
	return _ui_theme


static func apply_theme(root: Control) -> void:
	root.theme = ui_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func add_background(
	root: Control, tint_alpha: float = 0.36, draw_frame: bool = true
) -> void:
	var background := TextureRect.new()
	background.name = "PixelUiBackground"
	background.texture = BACKGROUND
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(background)

	if tint_alpha > 0.0:
		var tint := ColorRect.new()
		tint.name = "PixelUiPaperTint"
		tint.color = Color(PAPER, tint_alpha)
		tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(tint)

	if draw_frame:
		var frame := PanelContainer.new()
		frame.name = "PixelUiFolderFrame"
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.offset_left = 12
		frame.offset_top = 12
		frame.offset_right = -12
		frame.offset_bottom = -12
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame_style := paper_panel(0.0)
		frame_style.draw_center = false
		frame.add_theme_stylebox_override("panel", frame_style)
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(frame)


static func paper_panel(content_margin: float = 12.0) -> StyleBoxTexture:
	return _panel_style(_texture(false), content_margin)


static func wood_frame(content_margin: float = 12.0) -> StyleBoxTexture:
	return _panel_style(_texture(true), content_margin)


static func button(background: Color) -> StyleBoxTexture:
	var style := paper_panel(10.0)
	style.modulate_color = background
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


static func _panel_style(texture: Texture2D, content_margin: float) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = BORDER_SIZE
	style.texture_margin_right = BORDER_SIZE
	style.texture_margin_top = BORDER_SIZE
	style.texture_margin_bottom = BORDER_SIZE
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = content_margin
	style.content_margin_right = content_margin
	style.content_margin_top = content_margin
	style.content_margin_bottom = content_margin
	return style


static func _texture(wood: bool) -> ImageTexture:
	if wood and _wood_texture != null:
		return _wood_texture
	if not wood and _paper_texture != null:
		return _paper_texture
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var edge := mini(
				mini(x, y),
				mini(TEXTURE_SIZE - 1 - x, TEXTURE_SIZE - 1 - y)
			)
			image.set_pixel(x, y, _border_color(edge, wood))
	if wood:
		_add_wood_grain(image)
	else:
		_add_paper_fibers(image)
	var result := ImageTexture.create_from_image(image)
	if wood:
		_wood_texture = result
	else:
		_paper_texture = result
	return result


static func _border_color(edge: int, wood: bool) -> Color:
	if edge >= BORDER_SIZE:
		return Color("#F8F3E8")
	if wood:
		match edge:
			0:
				return Color("#38271D")
			1:
				return Color("#68462E")
			2:
				return Color("#A16C40")
			3:
				return Color("#D09A5D")
			4:
				return Color("#F0C985")
			_:
				return Color("#8C603A")
	match edge:
		0:
			return Color("#51412E")
		1:
			return Color("#886B47")
		2:
			return Color("#C0A276")
		3:
			return Color("#E7D7B8")
		4:
			return Color("#F4ECD9")
		_:
			return Color("#F8F3E8")


static func _add_paper_fibers(image: Image) -> void:
	var fiber := Color("#F0E9DA")
	var light_fiber := Color("#FCF9F1")
	_draw_fiber(image, 9, 12, 8, fiber)
	_draw_fiber(image, 24, 18, 11, light_fiber)
	_draw_fiber(image, 13, 30, 13, fiber)
	image.set_pixel(34, 10, fiber)
	image.set_pixel(21, 35, light_fiber)


static func _add_wood_grain(image: Image) -> void:
	for x in [9, 19, 31, 40]:
		image.set_pixel(x, 1, Color("#865A38"))
		image.set_pixel(x + 1, TEXTURE_SIZE - 2, Color("#B77F4A"))
	for y in [10, 22, 35]:
		image.set_pixel(1, y, Color("#8C5F3C"))
		image.set_pixel(TEXTURE_SIZE - 2, y + 1, Color("#C18A54"))


static func _draw_fiber(image: Image, x: int, y: int, length: int, color: Color) -> void:
	for offset in length:
		image.set_pixel(x + offset, y, color)
