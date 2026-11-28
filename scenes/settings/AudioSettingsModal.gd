extends CanvasLayer

signal closed(previous_pause_state: bool)

const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const LocalPlayerData = preload("res://scenes/user/LocalPlayerData.gd")
const INK := Color("#1E1815")

var _previous_pause_state := false
var _music_slider: HSlider
var _music_value: Label
var _sfx_slider: HSlider
var _sfx_value: Label
var _closing := false
var _root_control: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 130
	_build_interface()
	_root_control.modulate.a = 0.0
	create_tween().tween_property(_root_control, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	_music_slider.grab_focus()


func configure_pause_state(previous_pause_state: bool) -> void:
	_previous_pause_state = previous_pause_state


func _build_interface() -> void:
	_root_control = Control.new()
	_root_control.name = "AudioSettingsRoot"
	_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	PIXEL_UI_STYLE.apply_theme(_root_control)
	add_child(_root_control)
	var backdrop := ColorRect.new()
	backdrop.name = "ModalBackdrop"
	backdrop.color = Color(0.035, 0.027, 0.025, 0.78)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_control.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_control.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 370)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(14.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)

	var title := Label.new()
	title.text = tr("OPTIONS_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", INK)
	content.add_child(title)
	var divider := HSeparator.new()
	divider.add_theme_color_override("separator", Color("#94652A"))
	content.add_child(divider)

	_add_audio_control(content, tr("OPTIONS_MUSIC"), "music")
	_add_audio_control(content, tr("OPTIONS_SFX"), "sfx")
	_add_language_control(content)

	var close_button := Button.new()
	close_button.text = tr("UI_BACK")
	close_button.custom_minimum_size = Vector2(180, 40)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PIXEL_UI_STYLE.style_button(close_button, true)
	close_button.pressed.connect(_close)
	content.add_child(close_button)


func _add_audio_control(content: VBoxContainer, title: String, channel: String) -> void:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 4)
	content.add_child(section)
	var heading := HBoxContainer.new()
	section.add_child(heading)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 16)
	heading.add_child(label)
	var value := Label.new()
	value.custom_minimum_size.x = 50
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(value)
	var slider := HSlider.new()
	slider.name = "MusicSlider" if channel == "music" else "SfxSlider"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.focus_mode = Control.FOCUS_ALL
	slider.custom_minimum_size.y = 26
	var focus_style := PIXEL_UI_STYLE.flat_panel(Color("#FBF5E9"), 0.0, Color("#C88B32"))
	focus_style.set_border_width_all(2)
	slider.add_theme_stylebox_override("focus", focus_style)
	section.add_child(slider)
	if channel == "music":
		_music_slider = slider
		_music_value = value
		slider.value = AudioPreferences.music_percent
		slider.value_changed.connect(_on_music_changed)
	else:
		_sfx_slider = slider
		_sfx_value = value
		slider.value = AudioPreferences.sfx_percent
		slider.value_changed.connect(_on_sfx_changed)
	_update_percent(value, slider.value)


func _add_language_control(content: VBoxContainer) -> void:
	var heading := Label.new()
	heading.text = tr("OPTIONS_LANGUAGE")
	heading.add_theme_font_size_override("font_size", 16)
	content.add_child(heading)
	var picker := OptionButton.new()
	picker.add_item(tr("OPTIONS_SPANISH"), 0)
	picker.add_item(tr("OPTIONS_ENGLISH"), 1)
	picker.select(0 if TranslationServer.get_locale().begins_with("es") else 1)
	picker.item_selected.connect(_on_language_selected)
	content.add_child(picker)


func _on_music_changed(value: float) -> void:
	AudioPreferences.set_music_percent(value)
	_update_percent(_music_value, value)


func _on_sfx_changed(value: float) -> void:
	AudioPreferences.set_sfx_percent(value)
	_update_percent(_sfx_value, value)


func _update_percent(label: Label, value: float) -> void:
	label.text = "%d%%" % roundi(value)


func _on_language_selected(index: int) -> void:
	var locale := "es" if index == 0 else "en"
	if locale == TranslationServer.get_locale().left(2):
		return
	if LocalPlayerData.save_locale(locale):
		TranslationServer.set_locale(locale)
		_finish_close()
		get_tree().call_deferred("reload_current_scene")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	if _closing:
		return
	_closing = true
	var tween := create_tween()
	tween.tween_property(_root_control, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_finish_close)


func _finish_close() -> void:
	closed.emit(_previous_pause_state)
