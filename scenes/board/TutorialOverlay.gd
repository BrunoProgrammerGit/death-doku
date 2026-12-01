class_name DeathDokuTutorialOverlay
extends CanvasLayer

signal completed

const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const GOLD := Color("#F4D898")
const INK := Color("#1E1815")

var _steps: Array[Dictionary] = []
var _step_index: int = 0
var _frame: Control
var _step_label: Label
var _message_label: Label
var _next_button: Button
var _highlight_targets: Array[Control] = []
var _highlight_overlay: Control
var _pulse_time: float = 0.0
var _finished: bool = false


func configure(steps: Array[Dictionary]) -> void:
	_steps = steps.duplicate()


func restart() -> void:
	if _steps.is_empty():
		_finish()
		return
	_step_index = 0
	_finished = false
	_show_step()


func _ready() -> void:
	layer = 100
	var viewport := Control.new()
	viewport.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.theme = PIXEL_UI_STYLE.ui_theme()
	viewport.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(viewport)

	_highlight_overlay = Control.new()
	_highlight_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_highlight_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_overlay.draw.connect(_draw_highlight)
	viewport.add_child(_highlight_overlay)

	_frame = PanelContainer.new()
	_frame.name = "TutorialDialog"
	_frame.anchor_left = 0.04
	_frame.anchor_right = 0.96
	_frame.anchor_top = 1.0
	_frame.anchor_bottom = 1.0
	_frame.offset_top = -218
	_frame.offset_bottom = -12
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(12.0))
	viewport.add_child(_frame)
	get_viewport().size_changed.connect(_position_frame_away_from_targets)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	_frame.add_child(content)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	content.add_child(heading)
	var title := Label.new()
	title.text = tr("TUTORIAL_TITLE")
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_step_label = Label.new()
	_step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_step_label.add_theme_font_size_override("font_size", 13)
	_step_label.add_theme_color_override("font_color", INK)
	heading.add_child(_step_label)
	var separator := HSeparator.new()
	separator.add_theme_color_override("separator_color", Color("#C8BFA8"))
	content.add_child(separator)
	_message_label = Label.new()
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_message_label.add_theme_font_size_override("font_size", 14)
	_message_label.add_theme_color_override("font_color", INK)
	content.add_child(_message_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	var skip_button := Button.new()
	skip_button.text = tr("TUTORIAL_SKIP")
	skip_button.custom_minimum_size = Vector2(124, 32)
	skip_button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(skip_button)
	skip_button.pressed.connect(_finish)
	actions.add_child(skip_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_next_button = Button.new()
	_next_button.custom_minimum_size = Vector2(112, 32)
	_next_button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(_next_button)
	_next_button.pressed.connect(_advance)
	actions.add_child(_next_button)

	if _steps.is_empty():
		_finish()
	else:
		_show_step()


func _process(delta: float) -> void:
	_pulse_time += delta
	if is_instance_valid(_highlight_overlay):
		_highlight_overlay.queue_redraw()


func _show_step() -> void:
	var step: Dictionary = _steps[_step_index]
	_step_label.text = (
		tr("TUTORIAL_STEP") + " " + str(_step_index + 1) + "/" + str(_steps.size())
	)
	_message_label.text = tr(str(step.get("text_key", "")))
	_next_button.text = (
		tr("TUTORIAL_FINISH") if _step_index == _steps.size() - 1 else tr("TUTORIAL_NEXT")
	)
	_highlight_targets.clear()
	var target: Variant = step.get("target")
	if target is Control and is_instance_valid(target):
		_highlight_targets.append(target)
	elif target is Array:
		for target_value: Variant in target:
			if target_value is Control and is_instance_valid(target_value):
				_highlight_targets.append(target_value)
	if is_instance_valid(_highlight_overlay):
		_highlight_overlay.queue_redraw()
	_position_frame_away_from_targets()


func _position_frame_away_from_targets() -> void:
	if not is_instance_valid(_frame):
		return
	var viewport_height := get_viewport().get_visible_rect().size.y
	var target_center_y := -1.0
	for target in _highlight_targets:
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		var target_rect := target.get_global_rect()
		target_center_y = (
			target_rect.get_center().y
			if target_center_y < 0.0
			else (target_center_y + target_rect.get_center().y) * 0.5
		)
	var place_at_top := target_center_y >= viewport_height * 0.55
	_frame.anchor_top = 0.0 if place_at_top else 1.0
	_frame.anchor_bottom = 0.0 if place_at_top else 1.0
	_frame.offset_top = 12.0 if place_at_top else -218.0
	_frame.offset_bottom = 218.0 if place_at_top else -12.0


func _advance() -> void:
	if _finished:
		return
	if _step_index == _steps.size() - 1:
		_finish()
		return
	_step_index += 1
	_show_step()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	completed.emit()


func _draw_highlight() -> void:
	var target_rect := Rect2()
	var has_target := false
	for target in _highlight_targets:
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		target_rect = target.get_global_rect() if not has_target else target_rect.merge(target.get_global_rect())
		has_target = true
	if not has_target:
		return
	var alpha := 0.65 + 0.3 * absf(sin(_pulse_time * 4.0))
	_highlight_overlay.draw_rect(target_rect.grow(5.0), Color(GOLD, alpha), false, 3.0)
	_highlight_overlay.draw_rect(target_rect.grow(8.0), Color(INK, alpha * 0.7), false, 1.0)
