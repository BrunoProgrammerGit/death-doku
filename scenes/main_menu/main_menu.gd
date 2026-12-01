extends Control

const GOLD := Color("#da8d30")
const SURFACE := Color("#FAF6EC")
const TEXT := Color("#1E1815")
const MUTED := Color("#6E6259")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const LocalPlayerData = preload("res://scenes/user/LocalPlayerData.gd")
const ICON_PLAY = preload("res://assets/icons/menu_play.svg")
const ICON_TIMED = preload("res://assets/icons/menu_timed.svg")
const ICON_VERSUS = preload("res://assets/icons/menu_versus.svg")
const ICON_OPTIONS = preload("res://assets/icons/menu_options.svg")
const MENU_LABELS_ES := {
	"MENU_FOOTER": "DEATHDOKU",
	"MENU_PLAY": "JUGAR",
	"MENU_TIMED": "CONTRARRELOJ",
	"MENU_VERSUS": "MODO VERSUS",
	"MENU_OPTIONS": "OPCIONES"
}
const MENU_LABELS_EN := {
	"MENU_FOOTER": "DEATHDOKU",
	"MENU_PLAY": "PLAY",
	"MENU_TIMED": "TIMED",
	"MENU_VERSUS": "VERSUS MODE",
	"MENU_OPTIONS": "OPTIONS"
}
const MENU_BUTTON_SIZE := Vector2(250, 50)
const MENU_TITLE_SPACING := 36.0
const MENU_LOGO_OFFSET_Y := 20

var status_label: Label
var main_buttons: Array[Button] = []
var _options_window: Window
var _language_button: Button

func _ready() -> void:
	TranslationServer.set_locale(LocalPlayerData.load_locale())
	AudioManager.play_music("background")
	AudioManager.play_menu_ambience()
	
	PIXEL_UI_STYLE.apply_theme(self)
	_build_interface()
	call_deferred("_animate_main_buttons")


func _exit_tree() -> void:
	AudioManager.stop_menu_ambience()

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
	footer.name = "MenuFooter"
	footer.text = _menu_text("MENU_FOOTER")
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", SURFACE.darkened(0.08))
	content.add_child(footer)

	PIXEL_UI_STYLE.add_shadow_overlay(self)
	_build_language_button()
	var language_button := _make_menu_button(_language_button_text(), Color("#E6C792"))
	language_button.name = "LanguageButton"
	language_button.z_index = 21
	language_button.custom_minimum_size = Vector2(56, 38)
	language_button.add_theme_font_size_override("font_size", 12)
	language_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	language_button.offset_left = -80
	language_button.offset_top = -58
	language_button.offset_right = -24
	language_button.offset_bottom = -20
	language_button.pressed.connect(_toggle_language)
	language_button.pressed.connect(AudioManager.play_effect.bind("settings_button"))
	add_child(language_button)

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
	doku.add_theme_color_override("font_color", SURFACE)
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

	var play := _make_menu_button(_menu_text("MENU_PLAY"), Color("#E6C792"), ICON_PLAY)
	play.pressed.connect(_start_game)
	play.pressed.connect(AudioManager.play_effect.bind("menu_button"))
	menu.add_child(play)
	main_buttons.append(play)

	for mode in ["timed", "versus"]:
		var translation_key := "MENU_TIMED" if mode == "timed" else "MENU_VERSUS"
		var button_icon: Texture2D = ICON_TIMED if mode == "timed" else ICON_VERSUS
		var button := _make_menu_button(_menu_text(translation_key), SURFACE, button_icon)
		button.pressed.connect(_start_game.bind(mode))
		button.pressed.connect(AudioManager.play_effect.bind("menu_button"))
		menu.add_child(button)
		main_buttons.append(button)

	var options_button := _make_menu_button(_menu_text("MENU_OPTIONS"), SURFACE, ICON_OPTIONS)
	options_button.pressed.connect(_open_options)
	options_button.pressed.connect(AudioManager.play_effect.bind("settings_button"))
	menu.add_child(options_button)
	main_buttons.append(options_button)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", SURFACE)
	menu.add_child(status_label)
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


func _make_menu_button(label_text: String, color: Color, menu_icon: Texture2D = null) -> Button:
	var button := Button.new()
	button.text = label_text
	button.icon = menu_icon
	button.add_theme_constant_override("icon_max_width", 24)
	button.add_theme_constant_override("h_separation", 10)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	button.custom_minimum_size = MENU_BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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


func _menu_text(key: String) -> String:
	var translated := tr(key)
	if translated != key:
		return translated
	var locale := TranslationServer.get_locale().left(2).to_lower()
	var labels: Dictionary = MENU_LABELS_EN if locale == "en" else MENU_LABELS_ES
	return str(labels.get(key, key))


func _start_game(mode: String = "classic") -> void:
	if mode == "versus":
		if APIService.offline_mode:
			UIManager.show_toast(tr("OFFLINE_VERSUS_UNAVAILABLE"), "info")
			return
		APIService.selected_case = {}
		APIService.selected_mode = "versus"
		# La biblioteca conserva Volver y abre el inicio de sesión si hace falta.
		var library_error := get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")
		if library_error != OK:
			push_error("Could not open the case library: %s" % error_string(library_error))
		return
	APIService.selected_mode = mode
	var destination := (
		"res://scenes/board/GameBoard.tscn"
		if mode == "versus"
		else "res://scenes/cases/CaseLibrary.tscn"
	)
	var change_error := get_tree().change_scene_to_file(destination)
	if change_error != OK:
		push_error("Could not open the game scene: %s" % error_string(change_error))


func _build_options_window() -> void:
	_options_window = Window.new()
	_options_window.title = tr("MENU_OPTIONS")
	_options_window.size = Vector2i(420, 250)
	_options_window.min_size = Vector2i(360, 220)
	_options_window.exclusive = true
	_options_window.visible = false
	_options_window.close_requested.connect(_close_options)
	add_child(_options_window)
	_options_window.hide()

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(10.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_options_window.add_child(panel)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)

	var language_label := Label.new()
	language_label.text = tr("OPTIONS_LANGUAGE")
	language_label.add_theme_font_size_override("font_size", 18)
	content.add_child(language_label)
	var language_picker := OptionButton.new()
	language_picker.add_item(tr("OPTIONS_SPANISH"), 0)
	language_picker.add_item(tr("OPTIONS_ENGLISH"), 1)
	language_picker.select(0 if TranslationServer.get_locale().begins_with("es") else 1)
	language_picker.item_selected.connect(_on_language_selected)
	language_picker.item_selected.connect(func(_index: int): AudioManager.play_effect("ui_toggle"))
	content.add_child(language_picker)
	var close_button := _make_menu_button(tr("UI_BACK"), Color("#E6C792"))
	close_button.custom_minimum_size = Vector2(180, 40)
	close_button.add_theme_font_size_override("font_size", 14)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(_close_options)
	close_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	content.add_child(close_button)


func _build_language_button() -> void:
	_language_button = Button.new()
	_language_button.name = "LanguageButton"
	_language_button.text = _language_button_text()
	_language_button.custom_minimum_size = Vector2(56, 38)
	_language_button.anchor_left = 1.0
	_language_button.anchor_top = 1.0
	_language_button.anchor_right = 1.0
	_language_button.anchor_bottom = 1.0
	_language_button.offset_left = -76.0
	_language_button.offset_top = -58.0
	_language_button.offset_right = -20.0
	_language_button.offset_bottom = -20.0
	_language_button.add_theme_font_size_override("font_size", 14)
	_language_button.add_theme_color_override("font_color", TEXT)
	_language_button.add_theme_stylebox_override("normal", PIXEL_UI_STYLE.button(SURFACE))
	_language_button.add_theme_stylebox_override("hover", PIXEL_UI_STYLE.button(Color("#EFE2C4")))
	_language_button.add_theme_stylebox_override("pressed", PIXEL_UI_STYLE.button(Color("#DFCFA9"), true))
	_language_button.pressed.connect(_toggle_language)
	add_child(_language_button)
	_language_button.move_to_front()


func _language_button_text() -> String:
	return TranslationServer.get_locale().left(2).to_lower()


func _toggle_language() -> void:
	var locale := "en" if _language_button_text() == "es" else "es"
	if not LocalPlayerData.save_locale(locale):
		return
	TranslationServer.set_locale(locale)
	var reload_error := get_tree().reload_current_scene()
	if reload_error != OK:
		push_error("Could not refresh the menu language: %s" % error_string(reload_error))


func _open_options() -> void:
	UIManager.open_audio_settings()


func _close_options() -> void:
	if is_instance_valid(_options_window):
		_options_window.hide()


func _on_language_selected(index: int) -> void:
	var locale := "es" if index == 0 else "en"
	if locale == TranslationServer.get_locale().left(2):
		return
	if not LocalPlayerData.save_locale(locale):
		return
	TranslationServer.set_locale(locale)
	var reload_error := get_tree().reload_current_scene()
	if reload_error != OK:
		push_error("Could not refresh the menu language: %s" % error_string(reload_error))


func _animate_main_buttons() -> void:
	for index in main_buttons.size():
		var button := main_buttons[index]
		button.modulate.a = 0.0
		var intro := create_tween()
		intro.tween_interval(index * 0.08)
		intro.tween_property(button, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
