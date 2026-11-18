extends Control

const GOLD := Color("#da8d30")
const GOLD_DARK := Color("#71491E")
const SURFACE := Color("#F8F3E8")
const TEXT := Color("#1E1815")
const MUTED := Color("#6E6259")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const MENU_BUTTON_SIZE := Vector2(250, 50)
const MENU_TITLE_SPACING := 36.0
const MENU_LOGO_OFFSET_Y := 20

var status_label: Label
var main_buttons: Array[Button] = []

func _ready() -> void:
	PIXEL_UI_STYLE.apply_theme(self)
	_build_interface()
	call_deferred("_animate_main_buttons")

func _build_interface() -> void:
	PIXEL_UI_STYLE.add_background(self, 0.0, false, true)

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

	var center := CenterContainer.new()
	center.name = "MenuCenter"
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(center)
	center.add_child(_build_menu())

	var footer := Label.new()
	footer.text = tr("MENU_FOOTER")
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", MUTED.darkened(0.15))
	content.add_child(footer)

	add_child(_build_action_cluster())
	PIXEL_UI_STYLE.add_shadow_overlay(self)

func _build_menu() -> VBoxContainer:
	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = MENU_BUTTON_SIZE.x
	menu.add_theme_constant_override("separation", 14)

	var title_spacing := Control.new()
	title_spacing.name = "MenuTitleSpacing"
	title_spacing.custom_minimum_size.y = MENU_TITLE_SPACING
	menu.add_child(title_spacing)

	var logo := HBoxContainer.new()
	logo.name = "MenuLogo"
	logo.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.add_theme_constant_override("separation", 0)
	var death := Label.new()
	death.text = "DEATH"
	death.add_theme_font_size_override("font_size", 48)
	death.add_theme_color_override("font_color", GOLD)
	logo.add_child(death)
	var doku := Label.new()
	doku.text = "DOKU"
	doku.add_theme_font_size_override("font_size", 48)
	doku.add_theme_color_override("font_color", TEXT)
	logo.add_child(doku)
	menu.add_child(_make_vertical_offset_slot(logo, MENU_LOGO_OFFSET_Y, "MenuLogoSlot"))

	var subtitle := Label.new()
	subtitle.text = "LOGIC DEDUCTION MYSTERY"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", SURFACE)
	menu.add_child(subtitle)

	var separator := HSeparator.new()
	separator.add_theme_color_override("separator", GOLD.darkened(0.2))
	separator.custom_minimum_size.x = 130
	menu.add_child(separator)

	var play := _make_menu_button(tr("MENU_PLAY"), Color("#E6C98F"))
	play.pressed.connect(_start_game)
	menu.add_child(play)
	main_buttons.append(play)

	for label_text in [tr("MENU_TIMED"), tr("MENU_VERSUS"), tr("MENU_OPTIONS")]:
		var button := _make_menu_button(label_text, SURFACE)
		button.pressed.connect(_show_message.bind(label_text))
		menu.add_child(button)
		main_buttons.append(button)

	return menu

func _make_vertical_offset_slot(content: Control, offset_y: float, slot_name: String) -> CenterContainer:
	var slot := CenterContainer.new()
	slot.name = slot_name
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var offset_content := Control.new()
	offset_content.custom_minimum_size.x = MENU_BUTTON_SIZE.x
	offset_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_top = offset_y
	content.offset_bottom = offset_y
	offset_content.add_child(content)
	slot.add_child(offset_content)
	call_deferred("_configure_vertical_offset_slot", slot, offset_content, content)
	return slot

func _configure_vertical_offset_slot(slot: CenterContainer, offset_content: Control, content: Control) -> void:
	var content_height := content.get_combined_minimum_size().y
	slot.custom_minimum_size.y = content_height
	offset_content.custom_minimum_size.y = content_height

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
		button.custom_minimum_size = Vector2(44, 44)
		PIXEL_UI_STYLE.style_button(button)
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_show_message.bind(item))
		actions.add_child(button)
	return actions

func _make_menu_button(label_text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = MENU_BUTTON_SIZE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", TEXT)
	button.add_theme_color_override("font_pressed_color", TEXT)
	button.add_theme_color_override("font_hover_pressed_color", TEXT)
	button.add_theme_color_override("font_focus_color", TEXT)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", PIXEL_UI_STYLE.button(color))
	button.add_theme_stylebox_override("hover", PIXEL_UI_STYLE.button(Color("#EFE2C4")))
	button.add_theme_stylebox_override("pressed", PIXEL_UI_STYLE.button(Color("#DFCFA9"), true))
	button.add_theme_stylebox_override("focus", PIXEL_UI_STYLE.button(color))
	button.add_theme_stylebox_override("disabled", PIXEL_UI_STYLE.button(Color("#E8E2D6")))
	return button

func _start_game() -> void:
	var change_error := get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")
	if change_error != OK:
		push_error("Could not open the case library scene: %s" % error_string(change_error))

func _show_message(message: String) -> void:
	if status_label:
		status_label.text = message + "  |  " + tr("MENU_COMING_SOON")

func _animate_main_buttons() -> void:
	for index in main_buttons.size():
		var button := main_buttons[index]
		button.modulate.a = 0.0
		var intro := create_tween()
		intro.tween_interval(index * 0.08)
		intro.tween_property(button, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
