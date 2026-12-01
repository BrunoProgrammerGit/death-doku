class_name DeathDokuPixelUiStyle
extends RefCounted

const TEXTURE_SIZE := 48
const BORDER_SIZE := 6
const PAPER := Color("#F3EFE6")
const PAPER_BUTTON := Color("#F7F1E3")
const BUTTON_HOVER := Color("#EFE2C4")
const BUTTON_PRESSED := Color("#DFCFA9")
const TOGGLE_PRESSED := Color("#C86D3B")
const PRIMARY_BUTTON := Color("#3D6B4F")
const PRIMARY_HOVER := Color("#477B5C")
const PRIMARY_PRESSED := Color("#2F523D")
const INK := Color("#1E1815")
const MUTED_INK := Color("#6E6259")
const LIGHT_INK := Color("#FFFDF7")
const BORDER_INK := Color("#2B211B")
const ACCENT := Color("#94652A")
const FONT: FontFile = preload("res://assets/fonts/PixelifySans.ttf")
const BACKGROUND: Texture2D = preload("res://Imagenes/Fondo.png")
const BACKGROUND_ANIMATION_SHADER: Shader = preload("res://scenes/board/AnimatedBackground.gdshader")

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
		var is_toggle_control: bool = control_type == "CheckButton"
		var pressed_font: Color = LIGHT_INK if is_toggle_control else INK
		var pressed_background: Color = TOGGLE_PRESSED if is_toggle_control else BUTTON_PRESSED
		pixel_theme.set_color("font_color", control_type, INK)
		pixel_theme.set_color("font_hover_color", control_type, INK)
		pixel_theme.set_color("font_pressed_color", control_type, pressed_font)
		pixel_theme.set_color("font_hover_pressed_color", control_type, pressed_font)
		pixel_theme.set_color("font_focus_color", control_type, INK)
		pixel_theme.set_color("font_disabled_color", control_type, MUTED_INK)
		pixel_theme.set_font_size("font_size", control_type, 13)
		pixel_theme.set_stylebox("normal", control_type, button(PAPER_BUTTON))
		pixel_theme.set_stylebox("hover", control_type, button(BUTTON_HOVER))
		pixel_theme.set_stylebox("pressed", control_type, button(pressed_background, true))
		pixel_theme.set_stylebox(
			"hover_pressed",
			control_type,
			button(TOGGLE_PRESSED.darkened(0.08) if is_toggle_control else BUTTON_PRESSED, true)
		)
		pixel_theme.set_stylebox("focus", control_type, button(PAPER_BUTTON))
		pixel_theme.set_stylebox("disabled", control_type, button(Color("#E8E2D6")))
		pixel_theme.set_stylebox("disabled_pressed", control_type, button(Color("#D7C8B2"), true))
	pixel_theme.set_color("font_color", "LineEdit", INK)
	pixel_theme.set_color("font_placeholder_color", "LineEdit", MUTED_INK)
	pixel_theme.set_color("caret_color", "LineEdit", ACCENT)
	pixel_theme.set_font_size("font_size", "LineEdit", 13)
	pixel_theme.set_stylebox("normal", "LineEdit", flat_panel(Color("#FFFDF9"), 8.0))
	pixel_theme.set_stylebox(
		"focus", "LineEdit", flat_panel(Color("#FBF5E9"), 8.0)
	)
	pixel_theme.set_stylebox("read_only", "LineEdit", flat_panel(Color("#F1ECE2"), 8.0))
	pixel_theme.set_color("font_color", "TextEdit", INK)
	pixel_theme.set_color("font_readonly_color", "TextEdit", MUTED_INK)
	pixel_theme.set_color("font_placeholder_color", "TextEdit", MUTED_INK)
	pixel_theme.set_color("font_selected_color", "TextEdit", LIGHT_INK)
	pixel_theme.set_color("caret_color", "TextEdit", ACCENT)
	pixel_theme.set_color("selection_color", "TextEdit", Color("#94652A", 0.45))
	pixel_theme.set_stylebox("normal", "TextEdit", flat_panel(Color("#FFFDF9"), 8.0))
	pixel_theme.set_stylebox("focus", "TextEdit", flat_panel(Color("#FBF5E9"), 8.0))
	pixel_theme.set_stylebox("read_only", "TextEdit", flat_panel(Color("#F1ECE2"), 8.0))
	pixel_theme.set_stylebox("panel", "PanelContainer", paper_panel(10.0))
	pixel_theme.set_color("font_color", "TooltipLabel", INK)
	pixel_theme.set_font_size("font_size", "TooltipLabel", 14)
	pixel_theme.set_stylebox(
		"panel", "TooltipPanel", flat_panel(PAPER_BUTTON, 8.0, BORDER_INK, Vector2(2, 2))
	)
	_ui_theme = pixel_theme
	return _ui_theme


static func style_button(button_control: BaseButton, primary: bool = false) -> void:
	var is_toggle := button_control.toggle_mode
	var normal_background := PRIMARY_BUTTON if primary else PAPER_BUTTON
	var hover_background := PRIMARY_HOVER if primary else BUTTON_HOVER
	var pressed_background := BUTTON_PRESSED
	var hover_pressed_background := BUTTON_PRESSED
	if is_toggle:
		pressed_background = TOGGLE_PRESSED
		hover_pressed_background = TOGGLE_PRESSED.darkened(0.08)
	elif primary:
		pressed_background = PRIMARY_PRESSED
		hover_pressed_background = PRIMARY_PRESSED
	var pressed_font := LIGHT_INK if is_toggle or primary else INK
	var border_color := Color("#1E2E24") if primary else BORDER_INK
	button_control.add_theme_color_override(
		"font_color", LIGHT_INK if primary else INK
	)
	button_control.add_theme_color_override("font_hover_color", LIGHT_INK if primary else INK)
	button_control.add_theme_color_override("font_pressed_color", pressed_font)
	button_control.add_theme_color_override("font_hover_pressed_color", pressed_font)
	button_control.add_theme_color_override("font_focus_color", LIGHT_INK if primary else INK)
	button_control.add_theme_color_override("font_disabled_color", MUTED_INK)
	button_control.add_theme_stylebox_override(
		"normal", button(normal_background, false, border_color)
	)
	button_control.add_theme_stylebox_override(
		"hover", button(hover_background, false, border_color)
	)
	button_control.add_theme_stylebox_override(
		"pressed", button(pressed_background, true, border_color)
	)
	button_control.add_theme_stylebox_override(
		"hover_pressed", button(hover_pressed_background, true, border_color)
	)
	button_control.add_theme_stylebox_override(
		"focus", button(normal_background, false, border_color)
	)
	button_control.add_theme_stylebox_override(
		"disabled", button(Color("#E8E2D6"), false, border_color)
	)
	button_control.add_theme_stylebox_override(
		"disabled_pressed", button(Color("#D7C8B2"), true, border_color)
	)


static func apply_theme(root: Control) -> void:
	root.theme = ui_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func add_background(
	root: Control,
	tint_alpha: float = 0.36,
	draw_frame: bool = true,
	animate_ambient: bool = false
) -> void:
	var background := TextureRect.new()
	background.name = "PixelUiBackground"
	background.texture = BACKGROUND
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if animate_ambient:
		var background_material := ShaderMaterial.new()
		background_material.shader = BACKGROUND_ANIMATION_SHADER
		background_material.set_shader_parameter("flicker_intensity", 0.0)
		background.material = background_material
	root.add_child(background)

	if animate_ambient:
		_add_background_atmosphere(root)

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


static func add_shadow_overlay(root: Control) -> void:
	var overlay := ColorRect.new()
	overlay.name = "PixelUiLampShadowOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 20
	var overlay_material := ShaderMaterial.new()
	overlay_material.shader = BACKGROUND_ANIMATION_SHADER
	overlay_material.set_shader_parameter("shadow_overlay_mode", true)
	overlay.material = overlay_material
	root.add_child(overlay)


static func _add_background_atmosphere(root: Control) -> void:
	var dust := GPUParticles2D.new()
	dust.name = "BackgroundDust"
	dust.amount = 18
	dust.lifetime = 5.0
	dust.position = root.size * Vector2(0.27, 0.20)
	var dust_material := ParticleProcessMaterial.new()
	dust_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dust_material.emission_box_extents = Vector3(root.size.x * 0.12, root.size.y * 0.10, 0.0)
	dust_material.direction = Vector3(0.0, 1.0, 0.0)
	dust_material.spread = 12.0
	dust_material.gravity = Vector3(0.0, 2.0, 0.0)
	dust_material.initial_velocity_min = 0.5
	dust_material.initial_velocity_max = 2.0
	dust_material.scale_min = 0.75
	dust_material.scale_max = 1.25
	dust_material.color = Color(1.0, 0.91, 0.69, 0.32)
	dust.process_material = dust_material
	var dust_image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	dust_image.fill(Color.WHITE)
	dust.texture = ImageTexture.create_from_image(dust_image)
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(dust)
	_update_background_atmosphere_layout(root, dust, dust_material)
	root.resized.connect(
		_update_background_atmosphere_layout.bind(root, dust, dust_material)
	)

static func _update_background_atmosphere_layout(
	root: Control,
	dust: GPUParticles2D,
	dust_material: ParticleProcessMaterial
) -> void:
	dust.position = root.size * Vector2(0.27, 0.20)
	dust_material.emission_box_extents = Vector3(root.size.x * 0.12, root.size.y * 0.10, 0.0)


static func paper_panel(content_margin: float = 12.0) -> StyleBoxTexture:
	return _panel_style(_texture(false), content_margin)


static func wood_frame(content_margin: float = 12.0) -> StyleBoxTexture:
	return _panel_style(_texture(true), content_margin)


static func button(
	background: Color, pressed: bool = false, border_color: Color = BORDER_INK
) -> StyleBoxFlat:
	var button_style := flat_panel(background, 10.0, border_color, Vector2(2, 2))
	button_style.content_margin_top = 7.0 if pressed else 5.0
	button_style.content_margin_bottom = 5.0
	return button_style


static func flat_panel(
	background: Color,
	content_margin: float = 8.0,
	border_color: Color = BORDER_INK,
	shadow_offset: Vector2 = Vector2(3, 3)
) -> StyleBoxFlat:
	var flat_style := StyleBoxFlat.new()
	flat_style.bg_color = background
	flat_style.border_color = border_color
	flat_style.set_border_width_all(2)
	flat_style.set_corner_radius_all(0)
	flat_style.anti_aliasing = false
	flat_style.shadow_size = 0
	flat_style.shadow_offset = shadow_offset
	flat_style.shadow_color = Color(BORDER_INK, 0.35)
	flat_style.content_margin_left = content_margin
	flat_style.content_margin_right = content_margin
	flat_style.content_margin_top = content_margin
	flat_style.content_margin_bottom = content_margin
	return flat_style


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
