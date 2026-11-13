extends Control

const GOLD := Color("#ffc664")
const GOLD_DARK := Color("#e5a93b")
const BG := Color("#090e18")
const SURFACE := Color("#171c26")
const SURFACE_HIGH := Color("#252a35")
const TEXT := Color("#dee2f1")
const MUTED := Color("#d4c4af")
const RED := Color("#ffb3ad")

var status_label: Label
var main_buttons: Array[Button] = []

func _ready() -> void:
	_apply_html_fonts()
	_build_interface()
	call_deferred("_animate_main_buttons")

func _apply_html_fonts() -> void:
	var theme := Theme.new()
	var courier_prime := SystemFont.new()
	courier_prime.font_names = PackedStringArray(["Courier Prime", "Courier New"])
	var space_grotesk := SystemFont.new()
	space_grotesk.font_names = PackedStringArray(["Space Grotesk", "Segoe UI"])
	theme.set_font("font", "Label", courier_prime)
	theme.set_font("font", "Button", space_grotesk)
	theme.set_font("font", "PanelContainer", courier_prime)
	theme.set_font("font", "VBoxContainer", courier_prime)
	theme.set_font("font", "HBoxContainer", courier_prime)
	theme.set_font_size("font_size", "Label", 13)
	theme.set_font_size("font_size", "Button", 13)
	theme.set_font_size("font_size", "PanelContainer", 13)
	theme.set_font_size("font_size", "VBoxContainer", 13)
	theme.set_font_size("font_size", "HBoxContainer", 13)
	theme.default_font = courier_prime
	theme.default_font_size = 13
	theme.set_meta("ui_label_font", courier_prime)
	theme.set_meta("ui_button_font", space_grotesk)
	self.theme = theme

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var glow_texture := GradientTexture2D.new()
	glow_texture.width = 900
	glow_texture.height = 700
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.42)
	glow_texture.fill_to = Vector2(1.0, 0.88)
	var glow_gradient := Gradient.new()
	glow_gradient.set_color(0, Color(0.98, 0.74, 0.3, 0.2))
	glow_gradient.set_color(1, Color(0.12, 0.14, 0.18, 0.0))
	glow_texture.gradient = glow_gradient
	var glow_center := TextureRect.new()
	glow_center.texture = glow_texture
	glow_center.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow_center)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_right", 0)
	margin.add_theme_constant_override("margin_top", 0)
	margin.add_theme_constant_override("margin_bottom", 0)
	add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	content.add_child(_build_top_bar())

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(center)
	center.add_child(_build_menu())

	var footer := Label.new()
	footer.text = tr("MENU_FOOTER")
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", MUTED.darkened(0.15))
	content.add_child(footer)

	add_child(_build_action_cluster())

func _build_top_bar() -> Control:
	var header := PanelContainer.new()
	header.custom_minimum_size.y = 70
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color("#090e18")
	header_style.content_margin_left = 28
	header_style.content_margin_right = 28
	header_style.content_margin_top = 3
	header_style.content_margin_bottom = 3
	header.add_theme_stylebox_override("panel", header_style)

	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 64
	bar.add_theme_constant_override("separation", 14)
	header.add_child(bar)

	var brand := Label.new()
	brand.text = "DEATHDOKU"
	brand.add_theme_font_size_override("font_size", 19)
	brand.add_theme_color_override("font_color", GOLD)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(brand)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 4)
	for item: String in ["MENU_NAV_DOSSIER", "MENU_NAV_ARCHIVES", "MENU_NAV_FORENSICS", "MENU_NAV_CONFIG"]:
		var button := _make_text_button(tr(item), item == "MENU_NAV_DOSSIER")
		if item == "MENU_NAV_CONFIG":
			button.pressed.connect(_show_message.bind(tr("MENU_CONFIG_MESSAGE")))
		nav.add_child(button)
	bar.add_child(nav)

	var terminal := Label.new()
	terminal.text = "  " + tr("MENU_TERMINAL_ONLINE") + "  "
	terminal.add_theme_font_size_override("font_size", 11)
	terminal.add_theme_color_override("font_color", GOLD_DARK)
	bar.add_child(terminal)

	var language := Label.new()
	language.text = "  ◉ ES  "
	language.add_theme_font_size_override("font_size", 11)
	language.add_theme_color_override("font_color", MUTED)
	bar.add_child(language)

	return header

func _build_menu() -> VBoxContainer:
	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = 410
	menu.add_theme_constant_override("separation", 16)

	var logo := HBoxContainer.new()
	logo.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.add_theme_constant_override("separation", 0)
	var death := Label.new()
	death.text = "DEATH"
	death.add_theme_font_size_override("font_size", 48)
	death.add_theme_color_override("font_color", GOLD)
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Courier Prime Bold", "Courier New Bold", "Courier Prime"])
	death.add_theme_font_override("font", title_font)
	logo.add_child(death)
	var doku := Label.new()
	doku.text = "DOKU"
	doku.add_theme_font_size_override("font_size", 48)
	doku.add_theme_color_override("font_color", TEXT)
	doku.add_theme_font_override("font", title_font)
	logo.add_child(doku)
	menu.add_child(logo)

	var subtitle := Label.new()
	subtitle.text = "LOGIC DEDUCTION MYSTERY"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", MUTED)
	menu.add_child(subtitle)

	var separator := HSeparator.new()
	separator.add_theme_color_override("separator", GOLD.darkened(0.2))
	separator.custom_minimum_size.x = 130
	menu.add_child(separator)

	var play := _make_menu_button(tr("MENU_PLAY"), GOLD, Color("#432c00"))
	play.pressed.connect(_start_game)
	menu.add_child(play)
	main_buttons.append(play)

	for item in [
		[tr("MENU_TIMED"), GOLD],
		[tr("MENU_VERSUS"), RED],
		[tr("MENU_OPTIONS"), MUTED]
	]:
		var button := _make_menu_button(item[0], SURFACE, TEXT)
		button.add_theme_color_override("font_hover_color", item[1])
		button.pressed.connect(_show_message.bind(item[0]))
		menu.add_child(button)
		main_buttons.append(button)

	status_label = Label.new()
	status_label.text = tr("MENU_STATUS_READY")
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 10)
	status_label.add_theme_color_override("font_color", GOLD_DARK)
	menu.add_child(status_label)
	return menu

func _build_action_cluster() -> VBoxContainer:
	var actions := VBoxContainer.new()
	actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -80
	actions.offset_top = -184
	actions.offset_right = -24
	actions.offset_bottom = -24
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	for item in ["♜", "?", "⚙"]:
		var button := Button.new()
		button.text = item
		button.custom_minimum_size = Vector2(50, 50)
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_color_override("font_color", GOLD)
		button.add_theme_stylebox_override("normal", _stylebox(Color("#171c26"), 12, Color("#504535")))
		button.add_theme_stylebox_override("hover", _stylebox(SURFACE_HIGH, 12, GOLD))
		button.pressed.connect(_show_message.bind(item))
		actions.add_child(button)
	return actions

func _make_menu_button(label_text: String, color: Color, font_color: Color) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(410, 58)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_stylebox_override("normal", _stylebox(color, 26, Color("#504535")))
	button.add_theme_stylebox_override("hover", _stylebox(SURFACE_HIGH, 26, GOLD))
	button.add_theme_stylebox_override("pressed", _stylebox(color.darkened(0.15), 26, GOLD))
	return button

func _make_text_button(label_text: String, active: bool) -> Button:
	var button := Button.new()
	button.text = label_text
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", GOLD if active else MUTED)
	button.add_theme_stylebox_override("normal", _stylebox(SURFACE_HIGH if active else Color.TRANSPARENT, 4, Color.TRANSPARENT))
	button.add_theme_stylebox_override("hover", _stylebox(SURFACE_HIGH, 4, Color.TRANSPARENT))
	return button

func _stylebox(color: Color, radius: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = border_color
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style

func _start_game() -> void:
	status_label.text = tr("MENU_OPENING_BOARD")
	get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")

func _show_message(message: String) -> void:
	if status_label:
		status_label.text = message + "  |  " + tr("MENU_COMING_SOON")

func _animate_main_buttons() -> void:
	for index in main_buttons.size():
		var button := main_buttons[index]
		button.pivot_offset = button.size / 2.0
		button.mouse_entered.connect(_on_main_button_hover.bind(button))
		button.mouse_exited.connect(_on_main_button_exit.bind(button))
		button.modulate.a = 0.0
		var intro := create_tween()
		intro.tween_interval(index * 0.08)
		intro.tween_property(button, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)

	var pulse := create_tween().set_loops()
	pulse.tween_interval(2.4)
	pulse.tween_property(main_buttons[0], "scale", Vector2(1.015, 1.015), 0.45).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(main_buttons[0], "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)

func _on_main_button_hover(button: Button) -> void:
	var tween := create_tween()
	tween.tween_property(button, "scale", Vector2(1.035, 1.035), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_main_button_exit(button: Button) -> void:
	var tween := create_tween()
	tween.tween_property(button, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
