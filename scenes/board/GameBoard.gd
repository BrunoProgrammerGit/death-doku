class_name DeathDokuGameBoard extends Control

const GOLD := Color("#A77D36")
const MUTED := Color("#6E6259")
const ACCENT_RED := Color("#C94D48")
const INK := Color("#1E1815")
const TIMED_SECONDS_BY_DIFFICULTY := {
	"EASY": 180, "FACIL": 180, "FÁCIL": 180,
	"MEDIUM": 300, "MEDIO": 300, "MEDIA": 300,
	"HARD": 480, "DIFICIL": 480, "DIFÍCIL": 480, "EXPERT": 480
}
const PAPER_BORDER := Color("#C8BFA8")
const CHARACTER_CARD_SCENE: PackedScene = preload("res://scenes/board/CharacterCard.tscn")
const VISUAL_CATALOG := preload("res://data/case_visual_catalog.gd")
const OfflineDemoCase := preload("res://data/OfflineDemoCase.gd")
const SafeText := preload("res://core/SafeText.gd")
const BoardPositionState = preload("res://scenes/board/BoardPositionState.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const PIXEL_ICON_SCRIPT = preload("res://scenes/board/PixelArtIcon.gd")
const TUTORIAL_OVERLAY_SCRIPT = preload("res://scenes/board/TutorialOverlay.gd")
const LocalPlayerData = preload("res://scenes/user/LocalPlayerData.gd")

var case_data: Dictionary = {}
var is_tutorial_mode: bool = false
var cells: Array[DeathDokuBoardCell] = []
var positions: Array[Dictionary]:
	get:
		return _position_state.export_payload().get("positions", [])
var selected_cell: DeathDokuBoardCell
var selected_character: Dictionary = {}
var mark_mode: bool = false
var draft_mode: bool = false
var erase_mode: bool = false
var auto_x_mode: bool = false
var elapsed_seconds: int = 0
var time_limit_seconds: int = 600
var timed_match_id: String = ""
var classic_attempt_id: String = ""
var versus_match_id: String = ""
var hint_level: int = 1
var _max_hint_level: int = -1
var _pending_hint_level: int = 0
var _hint_request_in_flight: bool = false
var _timed_match_started: bool = false
var _countdown_audio_played: bool = false
var _timed_deadline_unix: int = 0
var _server_clock_offset: float = 0.0
var _audio_settings_pause_started_msec: int = -1
var _api_x_offset: int = 0
var _api_y_offset: int = 0
var _default_floor_id: String = ""
var _versus_waiting: bool = false
var _versus_case_pending: bool = false
var _versus_pending_case_id: String = ""
var _versus_joining_match_id: String = ""
var _versus_skipped_matches: Dictionary = {}
var _elapsed_remainder: float = 0.0
var _poll_elapsed: float = 0.0
var _result_open: bool = false
var _result_dialog_shown: bool = false
var _leave_confirmation_overlay: Control
var _request_started: bool = false
var _timed_out: bool = false
var _versus_cancel_in_flight: bool = false
var _cancel_versus_when_created: bool = false
var _versus_search_in_flight: bool = false
var _versus_creation_in_flight: bool = false
var _versus_retry_elapsed: float = 0.0
var _versus_opponent_name: String = ""
var _waiting_state_key: String = "BOARD_WAITING_FOR_MATCH"
var _waiting_animation_elapsed: float = 0.0
var _waiting_dots: int = 0
var _modal_layer: CanvasLayer
var _waiting_overlay: Control
var _waiting_message: Label
var _waiting_cancel_button: Button
## Set on auth_logged_out: stops timers/polling and blocks every server send.
var _session_ended: bool = false
var _saga_match_id: String = ""
var _saga_poll_elapsed: float = 0.0
var _saga_request_in_flight: bool = false
var _pending_saga_result: Dictionary = {}
var _case_title: Label
var _folder_case_title: Label
var _folder_case_metadata: Label
var _object_legend: PanelContainer
var _status: Label
var _timer_label: Label
var _timed_progress: ProgressBar
var _timed_total_seconds: int = 300
var _hint_button: Button
var _versus_status_label: Label
var _characters: GridContainer
var _clues: VBoxContainer
var _occupiable_legend: HFlowContainer
var _non_occupiable_legend: HFlowContainer
var _grid: GridContainer
var _board_layout: GridContainer
var _board_panel: PanelContainer
var _board_aspect: AspectRatioContainer
var _side_panel: PanelContainer
var _folder_transition_overlay: Control
var _folder_transition_dim: ColorRect
var _folder_transition_page: PanelContainer
var _folder_transition_cover: PanelContainer
var _folder_transition_title: Label
var _folder_transition_cover_title: Label
var _folder_transition_status: Label
var _mark_toggle: Button
var _draft_toggle: Button
var _erase_toggle: Button
var _auto_x_toggle: Button
var _action_row: HBoxContainer
var _validate_button: Button
var _tutorial_overlay: CanvasLayer
var _tutorial_result_dialog: Window
var _tutorial_pending: bool = false
var _tutorial_completed: bool = false
var _opponent_progress: ProgressBar
var _board_scroll: ScrollContainer
var _map_overlay_layer: Control
var _case_grid_revision: int = 0
var _rendered_case_id: String = ""
var _position_state: RefCounted = BoardPositionState.new()
var _clue_data: Array = []
var _hint_history: Array[Dictionary] = []


func _ready() -> void:
	if APIService.selected_mode == "versus" and not APIService.has_session():
		APIService.versus_queue_active = false
		APIService.selected_case = {}
		get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")
		return
	AudioManager.play_music("versus_music" if APIService.selected_mode == "versus" else "background")
	_build_interface()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_connect_api_signals()
	case_data = APIService.selected_case
	# A stale tutorial/practice state must not leave an online case without a match.
	if (
		APIService.selected_mode != "classic"
		and APIService.selected_mode != "timed"
		and APIService.selected_mode != "versus"
		and not _is_local_tutorial()
	):
		APIService.selected_mode = "classic"
	if APIService.selected_mode == "versus" and (case_data.is_empty() or not case_data.has("id")):
		_start_versus_queue()
		return
	if case_data.is_empty() or not case_data.has("id"):
		_status.text = tr("BOARD_SELECT_CASE")
		return
	is_tutorial_mode = bool(case_data.get("is_tutorial_mode", false))
	_case_title.text = SafeText.text(case_data.get("title"), tr("BOARD_TITLE"))
	if _case_title.text == tr("BOARD_TITLE"):
		_case_title.text = SafeText.text(case_data.get("name"), tr("BOARD_TITLE"))
	_update_folder_case_details(case_data)
	time_limit_seconds = SafeText.integer(
		case_data.get("timeLimitSeconds"), SafeText.integer(case_data.get("time_limit_seconds"), 600)
	)
	_status.text = tr("BOARD_LOADING_CASE")
	_show_case_folder_cover()
	if bool(case_data.get("localTutorial", false)):
		case_data["offlineDemo"] = true
		_on_case_loaded(case_data)
		return
	APIService.load_case(SafeText.text(case_data.get("id"), ""))


func _exit_tree() -> void:
	_timed_match_started = false
	APIService.versus_queue_active = false
	APIService.stop_versus_progress_stream()
	if is_inside_tree():
		get_viewport().gui_cancel_drag()
	APIService.clear_retry_action()
	_disconnect_api_signals()


func _process(delta: float) -> void:
	if _session_ended:
		return
	if _timed_out:
		_update_timer()
		return
	if is_instance_valid(_waiting_overlay) and _waiting_overlay.visible:
		_waiting_animation_elapsed += delta
		if _waiting_state_key == "BOARD_VERSUS_CONNECTED":
			if _waiting_animation_elapsed >= 1.4:
				_hide_versus_waiting()
		elif _waiting_animation_elapsed >= 0.4:
			_waiting_animation_elapsed = 0.0
			_waiting_dots = (_waiting_dots + 1) % 4
			_waiting_message.text = tr(_waiting_state_key) + ".".repeat(_waiting_dots)
	if not _saga_match_id.is_empty():
		_saga_poll_elapsed += delta
		if _saga_poll_elapsed >= 1.5 and not _saga_request_in_flight:
			_saga_poll_elapsed = 0.0
			_saga_request_in_flight = true
			APIService.load_match_saga_status(_saga_match_id)
		return
	if _result_open:
		return
	var versus_game_ready := (
		APIService.selected_mode != "versus"
		or (not _versus_waiting and not _versus_case_pending and not case_data.is_empty())
	)
	if versus_game_ready and (APIService.selected_mode != "timed" or _timed_match_started):
		_elapsed_remainder += delta
		if _elapsed_remainder >= 1.0:
			var whole_seconds := int(_elapsed_remainder)
			_elapsed_remainder -= whole_seconds
			elapsed_seconds += whole_seconds
	if APIService.selected_mode == "timed" and _timed_match_started:
		if _remaining_seconds() <= 0:
			_finish_timed_match()
	_update_timer()
	if APIService.selected_mode == "versus" and not versus_match_id.is_empty():
		_poll_elapsed += delta
		var progress_poll_interval := 3.0 if _versus_waiting else 15.0
		if _poll_elapsed >= progress_poll_interval:
			_poll_elapsed = 0.0
			if _versus_waiting:
				_request_versus_matches()
			else:
				APIService.load_versus_progress(versus_match_id)
	if (
		APIService.selected_mode == "versus"
		and versus_match_id.is_empty()
		and not _session_ended
		and _versus_retry_elapsed > 0.0
	):
		_versus_retry_elapsed -= delta
		if _versus_retry_elapsed <= 0.0:
			_request_versus_matches()


func _pause_for_audio_settings() -> void:
	_audio_settings_pause_started_msec = Time.get_ticks_msec()


func _resume_after_audio_settings() -> void:
	if _audio_settings_pause_started_msec < 0:
		return
	var pause_duration := float(Time.get_ticks_msec() - _audio_settings_pause_started_msec) / 1000.0
	_server_clock_offset += pause_duration
	_audio_settings_pause_started_msec = -1


func _build_interface() -> void:
	PIXEL_UI_STYLE.apply_theme(self)
	add_theme_color_override("font_color", INK)
	add_theme_color_override("font_hover_color", INK)
	add_theme_color_override("font_pressed_color", INK)
	add_theme_color_override("font_disabled_color", MUTED)
	var background := ColorRect.new()
	background.color = Color("#DCD6C8")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var folder_frame := PanelContainer.new()
	folder_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	folder_frame.offset_left = 12
	folder_frame.offset_top = 12
	folder_frame.offset_right = -12
	folder_frame.offset_bottom = -12
	folder_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var folder_style := _folder_style(Color.TRANSPARENT, 0.0)
	folder_style.draw_center = false
	folder_frame.add_theme_stylebox_override("panel", folder_style)
	folder_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(folder_frame)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	var header_panel := PanelContainer.new()
	header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header_panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(10.0))
	layout.add_child(header_panel)
	_timed_progress = ProgressBar.new()
	_timed_progress.name = "TimedUrgencyBar"
	_timed_progress.min_value = 0.0
	_timed_progress.max_value = 100.0
	_timed_progress.value = 100.0
	_timed_progress.show_percentage = false
	_timed_progress.custom_minimum_size.y = 16
	_timed_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timed_progress.visible = false
	_timed_progress.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_timed_progress.add_theme_stylebox_override(
		"background", PIXEL_UI_STYLE.flat_panel(Color("#E8E0CE"), 0.0, Color("#2B211B"), Vector2.ZERO)
	)
	_timed_progress.add_theme_stylebox_override(
		"fill", PIXEL_UI_STYLE.flat_panel(Color("#3D6B4F"), 0.0, Color("#2B211B"), Vector2.ZERO)
	)
	layout.add_child(_timed_progress)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	header_panel.add_child(header)
	_case_title = Label.new()
	_case_title.text = tr("BOARD_TITLE")
	_case_title.add_theme_font_size_override("font_size", 25)
	_case_title.add_theme_color_override("font_color", INK)
	_case_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_case_title)
	_timer_label = Label.new()
	_timer_label.custom_minimum_size = Vector2(96, 38)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.add_theme_color_override("font_color", INK)
	_timer_label.add_theme_stylebox_override("normal", PIXEL_UI_STYLE.paper_panel(4.0))
	header.add_child(_timer_label)
	_versus_status_label = Label.new()
	_versus_status_label.visible = false
	_versus_status_label.custom_minimum_size.x = 130
	_versus_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_versus_status_label.add_theme_font_size_override("font_size", 12)
	_versus_status_label.add_theme_color_override("font_color", INK)
	header.add_child(_versus_status_label)
	_opponent_progress = ProgressBar.new()
	_opponent_progress.custom_minimum_size = Vector2(90, 14)
	_opponent_progress.max_value = 1.0
	_opponent_progress.show_percentage = false
	_opponent_progress.visible = false
	_opponent_progress.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var progress_background := PIXEL_UI_STYLE.flat_panel(
		Color("#E6C792"), 0.0, Color("#2B211B"), Vector2.ZERO
	)
	progress_background.set_border_width_all(2)
	var progress_fill := PIXEL_UI_STYLE.flat_panel(
		Color("#3D6B4F"), 0.0, Color("#2B211B"), Vector2.ZERO
	)
	progress_fill.set_border_width_all(0)
	_opponent_progress.add_theme_stylebox_override("background", progress_background)
	_opponent_progress.add_theme_stylebox_override("fill", progress_fill)
	header.add_child(_opponent_progress)
	var tutorial_button := _button(tr("UI_TUTORIAL"))
	tutorial_button.pressed.connect(_show_tutorial)
	tutorial_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	header.add_child(tutorial_button)
	var back_button := _button(tr("UI_BACK"))
	back_button.pressed.connect(_leave_board)
	back_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	header.add_child(back_button)
	var settings_button := _button(tr("MENU_OPTIONS"))
	settings_button.pressed.connect(UIManager.open_audio_settings.bind(true))
	settings_button.pressed.connect(AudioManager.play_effect.bind("settings_button"))
	header.add_child(settings_button)

	_board_layout = GridContainer.new()
	_board_layout.columns = 2
	_board_layout.add_theme_constant_override("h_separation", 12)
	_board_layout.add_theme_constant_override("v_separation", 12)
	_board_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_scroll = ScrollContainer.new()
	_board_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_board_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layout.add_child(_board_scroll)
	_board_scroll.add_child(_board_layout)

	_board_panel = _panel()
	_board_panel.custom_minimum_size = Vector2(560, 500)
	_board_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var board_panel_style := _folder_style(Color("#F5EFE2"), 12.0)
	_board_panel.add_theme_stylebox_override("panel", board_panel_style)
	_board_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_board_layout.add_child(_board_panel)
	var board_margin := MarginContainer.new()
	board_margin.add_theme_constant_override("margin_left", 12)
	board_margin.add_theme_constant_override("margin_right", 12)
	board_margin.add_theme_constant_override("margin_top", 8)
	board_margin.add_theme_constant_override("margin_bottom", 8)
	_board_panel.add_child(board_margin)
	var board_content := VBoxContainer.new()
	board_content.add_theme_constant_override("separation", 4)
	board_margin.add_child(board_content)
	var board_header := HBoxContainer.new()
	board_header.add_theme_constant_override("separation", 8)
	board_content.add_child(board_header)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_header.add_child(header_spacer)
	var notes_row := HBoxContainer.new()
	notes_row.add_theme_constant_override("separation", 4)
	notes_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	notes_row.add_child(_tool_button("x", "Marcar / quitar X de descarte", true, _on_mark_mode_toggled))
	notes_row.add_child(_tool_button("eraser", "Borrar personaje o X de una celda", true, _on_erase_mode_toggled))
	notes_row.add_child(_tool_button("draft", "Modo Borrador (notas tentativas)", true, _on_draft_mode_toggled))
	notes_row.add_child(_tool_button("x_plus", tr("BOARD_AUTO_X_TOOLTIP"), true, _on_auto_x_toggled))
	_mark_toggle = notes_row.get_child(0) as Button
	_erase_toggle = notes_row.get_child(1) as Button
	_draft_toggle = notes_row.get_child(2) as Button
	_auto_x_toggle = notes_row.get_child(3) as Button
	board_header.add_child(notes_row)
	var board_center := CenterContainer.new()
	board_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_content.add_child(board_center)
	_board_aspect = AspectRatioContainer.new()
	_board_aspect.ratio = 1.0
	_board_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_board_aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_center.add_child(_board_aspect)
	_grid = GridContainer.new()
	_grid.columns = 9
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 0)
	_grid.add_theme_constant_override("v_separation", 0)
	_board_aspect.add_child(_grid)
	_map_overlay_layer = Control.new()
	_map_overlay_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_overlay_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_layer.z_index = 20
	_board_aspect.add_child(_map_overlay_layer)
	_object_legend = _build_object_legend()
	_object_legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_content.add_child(_object_legend)

	_side_panel = _panel()
	_side_panel.custom_minimum_size = Vector2(440, 580)
	_side_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side_panel_style := _folder_style(Color("#EFE5CE"), 12.0)
	_side_panel.add_theme_stylebox_override("panel", side_panel_style)
	_side_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_side_panel.add_theme_color_override("font_color", INK)
	_board_layout.add_child(_side_panel)
	_board_layout.move_child(_side_panel, 0)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	_side_panel.add_child(side)
	var case_header := HBoxContainer.new()
	case_header.add_theme_constant_override("separation", 8)
	side.add_child(case_header)
	_folder_case_title = Label.new()
	_folder_case_title.text = tr("BOARD_TITLE")
	_folder_case_title.add_theme_font_size_override("font_size", 16)
	_folder_case_title.add_theme_color_override("font_color", INK)
	_folder_case_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder_case_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	case_header.add_child(_folder_case_title)
	_folder_case_metadata = Label.new()
	_folder_case_metadata.add_theme_font_size_override("font_size", 12)
	_folder_case_metadata.add_theme_color_override("font_color", MUTED)
	_folder_case_metadata.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	case_header.add_child(_folder_case_metadata)
	side.add_child(_section_header(tr("BOARD_CLUES"), "clue"))
	var clues_scroll := ScrollContainer.new()
	clues_scroll.custom_minimum_size.y = 64
	side.add_child(clues_scroll)
	_clues = VBoxContainer.new()
	_clues.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clues.add_theme_constant_override("separation", 6)
	clues_scroll.add_child(_clues)

	side.add_child(_section_header(tr("BOARD_CHARACTERS"), "person"))
	var drag_instruction := Label.new()
	drag_instruction.text = tr("BOARD_DRAG_INSTRUCTION")
	drag_instruction.add_theme_color_override("font_color", MUTED)
	drag_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(drag_instruction)
	var character_scroll := ScrollContainer.new()
	character_scroll.custom_minimum_size.y = 300
	character_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(character_scroll)
	_characters = GridContainer.new()
	_characters.columns = 3
	_characters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_characters.add_theme_constant_override("h_separation", 8)
	_characters.add_theme_constant_override("v_separation", 8)
	character_scroll.add_child(_characters)

	_action_row = HBoxContainer.new()
	_action_row.alignment = BoxContainer.ALIGNMENT_END
	_action_row.add_theme_constant_override("separation", 8)
	side.add_child(_action_row)
	var hint_button := _button(tr("BOARD_GET_HINT"))
	_hint_button = hint_button
	hint_button.pressed.connect(_request_hint)
	hint_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	_action_row.add_child(hint_button)
	_validate_button = _button(tr("BOARD_VALIDATE"), true)
	_validate_button.pressed.connect(_validate_solution)
	_action_row.add_child(_validate_button)

	var footer := HBoxContainer.new()
	layout.add_child(footer)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", INK)
	footer.add_child(_status)
	_update_responsive_layout()
	_build_case_folder_transition()
	_build_versus_waiting_overlay()


func _set_validation_pending(pending: bool) -> void:
	if not is_instance_valid(_validate_button):
		return
	_validate_button.disabled = pending
	_validate_button.text = tr("BOARD_VALIDATING") if pending else tr("BOARD_VALIDATE")


func _retry_validation() -> void:
	if _timed_out or _session_ended:
		return
	_request_started = false
	_result_open = false
	_set_validation_pending(false)
	_validate_solution()


func _build_object_legend() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 112
	var panel_style := PIXEL_UI_STYLE.paper_panel(8.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	panel.add_child(content)
	var title := _section_header(tr("BOARD_CASE_OBJECTS"), "footprint")
	content.add_child(title)
	var occupiable_row := _build_object_legend_row(tr("BOARD_OCCUPIABLE"))
	var blocked_row := _build_object_legend_row(tr("BOARD_NOT_OCCUPIABLE"))
	content.add_child(occupiable_row)
	content.add_child(blocked_row)
	_occupiable_legend = occupiable_row.get_node("Scroll/Items") as HFlowContainer
	_non_occupiable_legend = blocked_row.get_node("Scroll/Items") as HFlowContainer
	return panel


func _build_object_legend_row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 136
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", INK)
	row.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var items := HFlowContainer.new()
	items.name = "Items"
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("h_separation", 6)
	items.add_theme_constant_override("v_separation", 4)
	scroll.add_child(items)
	return row


func _build_case_folder_transition() -> void:
	_folder_transition_overlay = Control.new()
	_folder_transition_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_folder_transition_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_folder_transition_overlay.z_index = 100
	_folder_transition_overlay.visible = false
	add_child(_folder_transition_overlay)
	_folder_transition_dim = ColorRect.new()
	_folder_transition_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_folder_transition_dim.color = Color("#222222", 0.16)
	_folder_transition_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_folder_transition_overlay.add_child(_folder_transition_dim)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_folder_transition_overlay.add_child(stage)

	_folder_transition_page = PanelContainer.new()
	_folder_transition_page.name = "CasePage"
	_position_folder_panel(_folder_transition_page, _case_folder_panel_size())
	var page_style := PIXEL_UI_STYLE.paper_panel(24.0)
	_folder_transition_page.add_theme_stylebox_override("panel", page_style)
	stage.add_child(_folder_transition_page)
	var page_content := VBoxContainer.new()
	page_content.alignment = BoxContainer.ALIGNMENT_CENTER
	page_content.add_theme_constant_override("separation", 14)
	_folder_transition_page.add_child(page_content)
	var page_title := Label.new()
	page_title.text = tr("BOARD_TITLE")
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_title.add_theme_font_size_override("font_size", 22)
	page_title.add_theme_color_override("font_color", INK)
	page_content.add_child(page_title)
	_folder_transition_title = Label.new()
	_folder_transition_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_folder_transition_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_folder_transition_title.add_theme_font_size_override("font_size", 28)
	_folder_transition_title.add_theme_color_override("font_color", INK)
	page_content.add_child(_folder_transition_title)
	_folder_transition_status = Label.new()
	_folder_transition_status.text = tr("BOARD_LOADING_CASE")
	_folder_transition_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_folder_transition_status.add_theme_color_override("font_color", MUTED)
	page_content.add_child(_folder_transition_status)

	_folder_transition_cover = PanelContainer.new()
	_folder_transition_cover.name = "FolderCover"
	_position_folder_panel(_folder_transition_cover, _case_folder_panel_size())
	var cover_style := PIXEL_UI_STYLE.wood_frame(24.0)
	_folder_transition_cover.add_theme_stylebox_override("panel", cover_style)
	stage.add_child(_folder_transition_cover)
	var cover_content := VBoxContainer.new()
	cover_content.alignment = BoxContainer.ALIGNMENT_CENTER
	cover_content.add_theme_constant_override("separation", 16)
	_folder_transition_cover.add_child(cover_content)
	var cover_header := Label.new()
	cover_header.text = "DEATHDOKU"
	cover_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover_header.add_theme_font_size_override("font_size", 18)
	cover_header.add_theme_color_override("font_color", INK)
	cover_content.add_child(cover_header)
	var cover_rule := HSeparator.new()
	cover_rule.add_theme_color_override("separator_color", PAPER_BORDER)
	cover_content.add_child(cover_rule)
	var cover_label := Label.new()
	cover_label.text = tr("BOARD_CASE_FILE")
	cover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover_label.add_theme_font_size_override("font_size", 16)
	cover_label.add_theme_color_override("font_color", INK)
	cover_content.add_child(cover_label)
	_folder_transition_cover_title = Label.new()
	_folder_transition_cover_title.text = tr("BOARD_TITLE")
	_folder_transition_cover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_folder_transition_cover_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_folder_transition_cover_title.add_theme_font_size_override("font_size", 29)
	_folder_transition_cover_title.add_theme_color_override("font_color", INK)
	cover_content.add_child(_folder_transition_cover_title)


func _build_versus_waiting_overlay() -> void:
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 100
	add_child(_modal_layer)
	_waiting_overlay = Control.new()
	_waiting_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_waiting_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_waiting_overlay.visible = false
	_modal_layer.add_child(_waiting_overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("#1E1815", 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_waiting_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 190)
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(18.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var title := Label.new()
	title.text = tr("BOARD_VERSUS_WAIT_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", INK)
	content.add_child(title)
	_waiting_message = Label.new()
	_waiting_message.text = tr(_waiting_state_key)
	_waiting_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_message.add_theme_color_override("font_color", INK)
	content.add_child(_waiting_message)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(actions)
	_waiting_cancel_button = _button(tr("BOARD_CANCEL_MATCH"))
	_waiting_cancel_button.pressed.connect(_cancel_versus_waiting)
	_waiting_cancel_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	actions.add_child(_waiting_cancel_button)


func _show_versus_waiting(state_key: String) -> void:
	_waiting_state_key = state_key
	_waiting_dots = 0
	_waiting_animation_elapsed = 0.0
	_waiting_message.text = tr(_waiting_state_key)
	_waiting_cancel_button.disabled = false
	_waiting_overlay.visible = true


func _hide_versus_waiting() -> void:
	if is_instance_valid(_waiting_overlay):
		_waiting_overlay.visible = false


func _show_versus_connected(display_name: String) -> void:
	_waiting_state_key = "BOARD_VERSUS_CONNECTED"
	_hide_versus_waiting()
	_versus_status_label.text = display_name


func _cancel_versus_waiting() -> void:
	if _versus_cancel_in_flight:
		return
	if versus_match_id.is_empty():
		_cancel_versus_when_created = true
		_waiting_cancel_button.disabled = true
		_waiting_state_key = "BOARD_CANCELLING_MATCH"
		_waiting_message.text = tr(_waiting_state_key)
		return
	_versus_cancel_in_flight = true
	_waiting_cancel_button.disabled = true
	_waiting_state_key = "BOARD_CANCELLING_MATCH"
	_waiting_message.text = tr(_waiting_state_key)
	APIService.cancel_versus_match(versus_match_id)


func _on_versus_match_cancelled(_match_data: Dictionary) -> void:
	APIService.versus_queue_active = false
	_versus_cancel_in_flight = false
	_cancel_versus_when_created = false
	_versus_waiting = false
	versus_match_id = ""
	_hide_versus_waiting()
	_return_to_main_menu()


func _position_folder_panel(panel: Control, panel_size: Vector2) -> void:
	panel.custom_minimum_size = panel_size
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -panel_size.x / 2.0
	panel.offset_top = -panel_size.y / 2.0
	panel.offset_right = panel_size.x / 2.0
	panel.offset_bottom = panel_size.y / 2.0


func _case_folder_panel_size() -> Vector2:
	var viewport_size := get_viewport_rect().size
	return Vector2(
		minf(560.0, maxf(280.0, viewport_size.x - 40.0)),
		minf(360.0, maxf(240.0, viewport_size.y - 40.0))
	)


func _show_case_folder_cover() -> void:
	if not is_instance_valid(_folder_transition_overlay):
		return
	var selected_title := SafeText.text(
		case_data.get("title"), SafeText.text(case_data.get("name"), tr("BOARD_TITLE"))
	)
	_folder_transition_title.text = selected_title
	_folder_transition_cover_title.text = selected_title
	_folder_transition_overlay.visible = true
	_folder_transition_dim.color.a = 0.78
	var folder_size := _case_folder_panel_size()
	_position_folder_panel(_folder_transition_page, folder_size)
	_position_folder_panel(_folder_transition_cover, folder_size)
	_folder_transition_page.scale = Vector2(0.97, 0.97)
	_folder_transition_page.pivot_offset = folder_size / 2.0
	_folder_transition_cover.rotation_degrees = 0.0
	_folder_transition_cover.scale = Vector2.ONE
	_folder_transition_cover.pivot_offset = folder_size / 2.0
	_folder_transition_cover.modulate = Color.WHITE
	_folder_transition_status.text = tr("BOARD_LOADING_CASE")


func _play_case_folder_opening() -> void:
	if not is_instance_valid(_folder_transition_overlay) or not _folder_transition_overlay.visible:
		return
	await get_tree().process_frame
	if not is_instance_valid(_folder_transition_overlay) or not is_instance_valid(_folder_transition_cover):
		return
	var cover_end_y := _folder_transition_cover.position.y - _folder_transition_cover.size.y - 36.0
	var cover_end_x := _folder_transition_cover.position.x + 24.0
	var tween := create_tween()
	tween.tween_property(
		_folder_transition_cover, "position:y", _folder_transition_cover.position.y - 16.0, 0.14
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(
		_folder_transition_cover, "rotation_degrees", -2.0, 0.14
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(
		_folder_transition_cover, "position:y", cover_end_y, 0.5
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(
		_folder_transition_cover, "position:x", cover_end_x, 0.5
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(
		_folder_transition_cover, "rotation_degrees", -7.0, 0.4
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(
		_folder_transition_cover, "modulate:a", 0.0, 0.25
	).set_delay(0.24)
	tween.parallel().tween_property(_folder_transition_page, "scale", Vector2.ONE, 0.5)
	tween.parallel().tween_property(_folder_transition_dim, "color:a", 0.0, 0.64)
	tween.finished.connect(_finish_case_folder_transition)


func _finish_case_folder_transition() -> void:
	if is_instance_valid(_folder_transition_overlay):
		_folder_transition_overlay.queue_free()
	_folder_transition_overlay = null
	_folder_transition_dim = null
	_folder_transition_page = null
	_folder_transition_cover = null
	_folder_transition_title = null
	_folder_transition_cover_title = null
	_folder_transition_status = null
	call_deferred("_start_tutorial_if_pending")


func _start_tutorial_if_pending() -> void:
	if not _tutorial_pending or not is_inside_tree():
		return
	_tutorial_pending = false
	_show_tutorial()


func _show_tutorial() -> void:
	if cells.is_empty() or case_data.is_empty():
		_status.text = tr("BOARD_LOADING_CASE")
		return
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.call("restart")
		return
	var steps: Array[Dictionary] = _tutorial_steps()
	_tutorial_overlay = TUTORIAL_OVERLAY_SCRIPT.new() as CanvasLayer
	_tutorial_overlay.name = "TutorialOverlay"
	_tutorial_overlay.call("configure", steps)
	_tutorial_overlay.connect("completed", _on_tutorial_finished)
	add_child(_tutorial_overlay)


func _tutorial_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = [
		{
			"text_key": "TUTORIAL_WELCOME",
			"target": null
		},
		{
			"text_key": "TUTORIAL_BOARD",
			"target": _board_panel
		},
		{
			"text_key": "TUTORIAL_CLUES",
			"target": _side_panel
		},
		{
			"text_key": "TUTORIAL_X_MODE",
			"target": _mark_toggle
		},
		{
			"text_key": "TUTORIAL_AUTO_X",
			"target": _auto_x_toggle
		},
		{
			"text_key": "TUTORIAL_DRAFT",
			"target": [_draft_toggle, _erase_toggle]
		},
		{
			"text_key": "TUTORIAL_HINT_VALIDATE",
			"target": _action_row
		}
	]
	return steps


func _on_tutorial_finished() -> void:
	_tutorial_pending = false
	_close_tutorial()


func _close_tutorial() -> void:
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.queue_free()
	_tutorial_overlay = null


func _connect_api_signals() -> void:
	APIService.case_loaded.connect(_on_case_loaded)
	APIService.classic_match_created.connect(_on_classic_match_created)
	APIService.classic_attempt_finished.connect(_on_classic_attempt_finished)
	APIService.case_hint_received.connect(_on_hint_received)
	APIService.timed_match_created.connect(_on_timed_match_created)
	APIService.timed_match_finished.connect(_on_timed_match_finished)
	APIService.versus_matches_loaded.connect(_on_open_matches_loaded)
	APIService.versus_match_created.connect(_on_versus_match_ready)
	APIService.versus_match_joined.connect(_on_versus_match_ready)
	APIService.versus_match_cancelled.connect(_on_versus_match_cancelled)
	APIService.versus_progress_received.connect(_on_versus_progress_received)
	APIService.versus_result_received.connect(_on_versus_result_received)
	APIService.match_saga_status_received.connect(_on_match_saga_status_received)
	APIService.api_error.connect(_on_api_error)
	APIService.feature_unavailable.connect(_on_feature_unavailable)
	APIService.auth_logged_out.connect(_on_logged_out)


func _disconnect_api_signals() -> void:
	_disconnect_signal(APIService.case_loaded, _on_case_loaded)
	_disconnect_signal(APIService.classic_match_created, _on_classic_match_created)
	_disconnect_signal(APIService.classic_attempt_finished, _on_classic_attempt_finished)
	_disconnect_signal(APIService.case_hint_received, _on_hint_received)
	_disconnect_signal(APIService.timed_match_created, _on_timed_match_created)
	_disconnect_signal(APIService.timed_match_finished, _on_timed_match_finished)
	_disconnect_signal(APIService.versus_matches_loaded, _on_open_matches_loaded)
	_disconnect_signal(APIService.versus_match_created, _on_versus_match_ready)
	_disconnect_signal(APIService.versus_match_joined, _on_versus_match_ready)
	_disconnect_signal(APIService.versus_match_cancelled, _on_versus_match_cancelled)
	_disconnect_signal(APIService.versus_progress_received, _on_versus_progress_received)
	_disconnect_signal(APIService.versus_result_received, _on_versus_result_received)
	_disconnect_signal(APIService.match_saga_status_received, _on_match_saga_status_received)
	_disconnect_signal(APIService.profile_loaded, _on_versus_queue_profile_loaded)
	_disconnect_signal(APIService.api_error, _on_api_error)
	_disconnect_signal(APIService.feature_unavailable, _on_feature_unavailable)
	_disconnect_signal(APIService.auth_logged_out, _on_logged_out)


func _disconnect_signal(source: Signal, callback: Callable) -> void:
	if source.is_connected(callback):
		source.disconnect(callback)


func _update_responsive_layout() -> void:
	if not is_instance_valid(_board_layout):
		return
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 900
	_board_layout.columns = 1 if compact else 2
	if compact:
		_board_layout.move_child(_board_panel, 0)
	else:
		_board_layout.move_child(_side_panel, 0)
	_characters.columns = 3
	_side_panel.custom_minimum_size = (Vector2(0, 600) if compact else Vector2(440, 580))
	_board_panel.custom_minimum_size = (Vector2(0, 470) if compact else Vector2(560, 500))
	_update_board_size()


func _update_board_size() -> void:
	if not is_instance_valid(_board_aspect):
		return
	var rows := maxi(1, SafeText.integer(case_data.get("rows"), 1))
	var columns := maxi(1, SafeText.integer(case_data.get("columns"), 1))
	var viewport_size := get_viewport_rect().size
	var panel_size := _board_panel.size
	if panel_size.x <= 0.0:
		panel_size.x = _board_panel.custom_minimum_size.x
		if panel_size.x <= 0.0:
			panel_size.x = viewport_size.x * 0.9
	if panel_size.y <= 0.0:
		panel_size.y = _board_panel.custom_minimum_size.y
		if panel_size.y <= 0.0:
			panel_size.y = viewport_size.y * 0.55
	var available_width := maxf(0.0, panel_size.x - 48.0)
	var legend_height := (
		_object_legend.get_combined_minimum_size().y
		if is_instance_valid(_object_legend)
		else 112.0
	)
	var available_height := maxf(0.0, panel_size.y - 48.0 - 36.0 - legend_height - 8.0)
	var fit_cell := minf(available_width / float(columns), available_height / float(rows))
	var cell_size := clampf(fit_cell, 36.0, 84.0)
	_board_aspect.ratio = float(columns) / float(rows)
	_board_aspect.custom_minimum_size = Vector2(columns * cell_size, rows * cell_size)
	for cell in cells:
		cell.custom_minimum_size = Vector2(cell_size, cell_size)


func _on_case_loaded(dto: Dictionary) -> void:
	if _session_ended:
		return
	if SafeText.text(dto.get("id"), "") != SafeText.text(case_data.get("id"), ""):
		return
	if not _validate_case_dto(dto):
		_status.text = tr("BOARD_CASE_INVALID")
		UIManager.show_toast(_status.text, "error")
		_finish_case_folder_transition()
		return
	if APIService.selected_mode == "classic":
		APIService.classic_match_id = ""
		classic_attempt_id = ""
	var new_case_id := SafeText.text(dto.get("id"), "")
	if _rendered_case_id != new_case_id:
		selected_character.clear()
		_hint_history.clear()
		hint_level = 1
		_max_hint_level = -1
		_pending_hint_level = 0
		_hint_request_in_flight = false
		if is_instance_valid(_hint_button):
			_hint_button.disabled = false
		_tutorial_completed = false
		_result_dialog_shown = false
		_close_tutorial()
	_rendered_case_id = new_case_id
	_versus_pending_case_id = ""
	case_data = dto
	is_tutorial_mode = (
		new_case_id == OfflineDemoCase.CASE_ID
		and (bool(dto.get("localTutorial", false)) or bool(dto.get("offlineDemo", false)))
	)
	if is_tutorial_mode and dto.get("hints") is Array:
		_max_hint_level = (dto.get("hints") as Array).size()
		if is_instance_valid(_hint_button):
			_hint_button.disabled = _max_hint_level == 0
	APIService.selected_case = dto
	_case_title.text = SafeText.text(dto.get("title"), tr("BOARD_TITLE"))
	if is_instance_valid(_folder_transition_title):
		_folder_transition_title.text = _case_title.text
		_folder_transition_cover_title.text = _case_title.text
	var case_visuals: Variant = dto.get("visuals", {})
	if case_visuals is Dictionary:
		_default_floor_id = SafeText.text(case_visuals.get("floorId"), "")
	else:
		_default_floor_id = ""
	_update_folder_case_details(dto)
	_clue_data = dto.get("clues", []).duplicate(true) if dto.get("clues") is Array else []
	_build_case_grid(dto)
	_build_character_cards(dto.get("characters", []))
	_render_clues()
	var local_practice := APIService.offline_mode or bool(dto.get("offlineDemo", false))
	_timed_progress.visible = false
	_tutorial_pending = (
		new_case_id == OfflineDemoCase.CASE_ID
		and (
			is_tutorial_mode
			or APIService.offline_mode
			or bool(dto.get("offlineDemo", false))
		)
	)
	_status.text = tr("OFFLINE_DEMO_STATUS") if local_practice else tr("BOARD_READY")
	if local_practice:
		if APIService.selected_mode == "timed":
			_timed_match_started = false
			_status.text = tr("OFFLINE_DEMO_STATUS")
		elif APIService.selected_mode == "versus":
			APIService.selected_mode = "classic"
			_status.text = tr("OFFLINE_VERSUS_UNAVAILABLE")
	elif APIService.selected_mode == "timed":
		time_limit_seconds = _timed_duration_for_case(dto)
		_timed_total_seconds = time_limit_seconds
		_timed_progress.visible = true
		_timed_progress.value = 100.0
		APIService.start_timed_match(SafeText.text(dto.get("id"), ""), time_limit_seconds)
	elif APIService.selected_mode == "versus":
		_versus_status_label.visible = true
		_opponent_progress.visible = true
		if versus_match_id.is_empty():
			_show_versus_waiting("BOARD_WAITING_FOR_MATCH")
			if not APIService.access_token.is_empty():
				APIService.load_current_user()
			APIService.load_open_versus_matches()
		elif _versus_case_pending:
			_versus_case_pending = false
			_versus_waiting = false
			_status.text = tr("BOARD_VERSUS_READY")
			if not _versus_opponent_name.is_empty():
				_show_versus_connected(_versus_opponent_name)
			_send_versus_progress()
	elif APIService.selected_mode == "classic" and not APIService.access_token.is_empty():
		APIService.start_classic_match(SafeText.text(dto.get("id"), ""))
	_update_timer()
	_update_board_size()
	if is_instance_valid(_folder_transition_status):
		_folder_transition_status.text = tr("BOARD_READY")
	_play_case_folder_opening()


func _start_versus_queue() -> void:
	APIService.versus_queue_active = true
	_versus_case_pending = true
	_versus_status_label.visible = true
	_opponent_progress.visible = true
	_status.text = tr("BOARD_WAITING_FOR_MATCH")
	_show_versus_waiting("BOARD_WAITING_FOR_MATCH")
	if not APIService.current_user_id.is_empty():
		_request_versus_matches()
		return
	if not APIService.profile_loaded.is_connected(_on_versus_queue_profile_loaded):
		APIService.profile_loaded.connect(
			_on_versus_queue_profile_loaded, CONNECT_ONE_SHOT
		)
	APIService.load_current_user()


func _on_versus_queue_profile_loaded(_profile: Dictionary) -> void:
	if not _session_ended and APIService.selected_mode == "versus":
		_request_versus_matches()


func _request_versus_matches() -> void:
	if _session_ended or _versus_search_in_flight or APIService.selected_mode != "versus":
		return
	_versus_search_in_flight = true
	APIService.load_open_versus_matches()


func _build_case_grid(dto: Dictionary) -> void:
	for child in _grid.get_children():
		child.queue_free()
	_case_grid_revision += 1
	_clear_map_overlays()
	cells.clear()
	var rows := maxi(1, SafeText.integer(dto.get("rows"), 1))
	var columns := maxi(1, SafeText.integer(dto.get("columns"), 1))
	_grid.columns = columns
	_board_aspect.ratio = float(columns) / float(rows)
	var cells_by_coordinate: Dictionary = {}
	var occupiable_by_coordinate: Dictionary = {}
	for cell_data: Variant in dto.get("cells", []):
		if not cell_data is Dictionary:
			continue
		var key := _coordinate_key(
			SafeText.integer(cell_data.get("x"), 0) - _api_x_offset,
			SafeText.integer(cell_data.get("y"), 0) - _api_y_offset
		)
		cells_by_coordinate[key] = cell_data
		occupiable_by_coordinate[key] = bool(cell_data.get("occupable", false))
	_position_state.configure(SafeText.text(dto.get("id"), ""), rows, columns, occupiable_by_coordinate)
	var room_groups := _room_names_by_coordinate(cells_by_coordinate, rows, columns, dto.get("rooms", []))
	var room_floor_ids := _room_floor_ids(dto.get("rooms", []))
	var room_palette_indices := _room_palette_indices(cells_by_coordinate, rows, columns)
	var walls_by_coordinate := _wall_sides_by_coordinate(
		dto.get("walls", []), rows, columns, cells_by_coordinate
	)
	var objects_by_coordinate := _objects_by_coordinate(dto.get("objects", []), cells_by_coordinate)
	var displayed_cells: Dictionary = {}
	for y in range(rows):
		for x in range(columns):
			var key := _coordinate_key(x, y)
			if not cells_by_coordinate.has(key):
				continue
			var cell_dto: Dictionary = cells_by_coordinate[key]
			var occupable: bool = bool(cell_dto.get("occupable", false))
			var cell := DeathDokuBoardCell.new()
			cell.board = self
			var visual_data: Variant = cell_dto.get("visual", {})
			var visual: Dictionary = visual_data.duplicate() if visual_data is Dictionary else {}
			var room_id := SafeText.text(cell_dto.get("roomId"), "")
			if room_id.is_empty() and SafeText.text(cell_dto.get("type"), "") == "ROOM":
				var legacy_name := SafeText.text(cell_dto.get("name"), "")
				if not legacy_name.is_empty():
					room_id = "legacy:" + legacy_name
			var cell_floor_id := SafeText.text(visual.get("floorId"), "")
			var room_floor_id := SafeText.text(room_floor_ids.get(room_id), "")
			if not room_floor_id.is_empty() and (
				cell_floor_id.is_empty() or cell_floor_id == _default_floor_id
			):
				visual["floorId"] = room_floor_id
			elif cell_floor_id.is_empty():
				visual["floorId"] = _default_floor_id
			var object_info: Dictionary = objects_by_coordinate.get(key, {})
			var object_texture: Texture2D = null
			var multi_cell_object := bool(object_info.get("multiCell", false))
			if not multi_cell_object:
				var object_visual_id := SafeText.text(object_info.get("visualId"), "")
				if not object_visual_id.is_empty():
					object_texture = VISUAL_CATALOG.texture_for(object_visual_id)
				if object_texture == null:
					object_texture = VISUAL_CATALOG.texture_for(SafeText.text(visual.get("obstacleId"), ""))
			var wall_sides: Array[String] = []
			for wall_side: Variant in walls_by_coordinate.get(key, []):
				wall_sides.append(str(wall_side))
			cell.configure(
				x, y, occupable, SafeText.text(cell_dto.get("name"), ""), visual,
				room_id, "", wall_sides,
				"" if multi_cell_object else SafeText.text(object_info.get("label"), ""),
				object_texture, SafeText.integer(room_palette_indices.get(room_id), -1)
			)
			cell.object_ids = object_info.get("ids", [])
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cell.pressed.connect(_on_cell_pressed.bind(cell))
			_grid.add_child(cell)
			cells.append(cell)
			displayed_cells[key] = cell
	_render_object_legend(cells_by_coordinate, objects_by_coordinate)
	call_deferred(
		"_render_map_overlays", _case_grid_revision, room_groups, displayed_cells, objects_by_coordinate
	)
	if cells.is_empty():
		_status.text = tr("BOARD_EMPTY_GRID")
	else:
		_sync_position_views()
	_update_board_size()


func _room_names_by_coordinate(
	cells_by_coordinate: Dictionary, rows: int, columns: int, rooms_value: Variant
) -> Array[Dictionary]:
	var names_by_id: Dictionary = {}
	if rooms_value is Array:
		for room_value: Variant in rooms_value:
			if not room_value is Dictionary:
				continue
			var room_dto: Dictionary = room_value
			var room_id := SafeText.text(room_dto.get("id"), "")
			var room_name := SafeText.text(room_dto.get("name"), "")
			if not room_id.is_empty() and not room_name.is_empty():
				names_by_id[room_id] = room_name
	var groups: Dictionary = {}
	var room_order: Array[String] = []
	for y in range(rows):
		for x in range(columns):
			var key := _coordinate_key(x, y)
			if not cells_by_coordinate.has(key):
				continue
			var dto: Dictionary = cells_by_coordinate[key]
			if SafeText.text(dto.get("type"), "") != "ROOM":
				continue
			var room_id := SafeText.text(dto.get("roomId"), "")
			if room_id.is_empty():
				var legacy_name := SafeText.text(dto.get("name"), "")
				if not legacy_name.is_empty():
					room_id = "legacy:" + legacy_name
			if room_id.is_empty():
				continue
			if not groups.has(room_id):
				groups[room_id] = {"id": room_id, "name": "", "cells": []}
				room_order.append(room_id)
			var group: Dictionary = groups[room_id]
			var room_name := SafeText.text(
				names_by_id.get(room_id),
				SafeText.text(dto.get("roomName"), SafeText.text(dto.get("name"), ""))
			)
			if SafeText.text(group.get("name"), "").is_empty() and not room_name.is_empty():
				group["name"] = room_name
			var room_cells: Array = group.get("cells", [])
			room_cells.append(Vector2i(x, y))
			group["cells"] = room_cells
			groups[room_id] = group
	var result: Array[Dictionary] = []
	for room_id: String in room_order:
		var group: Dictionary = groups[room_id]
		if not SafeText.text(group.get("name"), "").is_empty():
			result.append(group)
	return result


func _room_floor_ids(rooms_value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not rooms_value is Array:
		return result
	for room_value: Variant in rooms_value:
		if not room_value is Dictionary:
			continue
		var room_dto: Dictionary = room_value
		var room_id := SafeText.text(room_dto.get("id"), "")
		var floor_id := SafeText.text(room_dto.get("floorId"), "")
		if not room_id.is_empty() and not floor_id.is_empty():
			result[room_id] = floor_id
	return result


func _room_palette_indices(cells_by_coordinate: Dictionary, rows: int, columns: int) -> Dictionary:
	var result: Dictionary = {}
	for y in range(rows):
		for x in range(columns):
			var key := _coordinate_key(x, y)
			if not cells_by_coordinate.has(key):
				continue
			var room_id := _room_id_for_cell(cells_by_coordinate[key])
			if not room_id.is_empty() and not result.has(room_id):
				result[room_id] = result.size()
	return result


func _objects_by_coordinate(objects_value: Variant, cells_by_coordinate: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	if not objects_value is Array:
		return result
	for object_value: Variant in objects_value:
		if not object_value is Dictionary or not object_value.get("cells") is Array:
			continue
		var object_dto: Dictionary = object_value
		var object_cells: Array = object_dto.get("cells", [])
		var valid_keys: Array[String] = []
		for coordinate: Variant in object_cells:
			if not coordinate is Dictionary:
				continue
			var x := SafeText.integer(coordinate.get("x"), -1) - _api_x_offset
			var y := SafeText.integer(coordinate.get("y"), -1) - _api_y_offset
			var key := _coordinate_key(x, y)
			if cells_by_coordinate.has(key) and not valid_keys.has(key):
				valid_keys.append(key)
		if valid_keys.is_empty():
			continue
		var label := SafeText.text(object_dto.get("name"), SafeText.text(object_dto.get("type"), tr("BOARD_OBJECT")))
		var visual_id := SafeText.text(object_dto.get("visualId"), "")
		if visual_id.is_empty():
			for key: String in valid_keys:
				var cell_dto: Dictionary = cells_by_coordinate[key]
				var visual: Variant = cell_dto.get("visual", {})
				if visual is Dictionary:
					visual_id = SafeText.text(visual.get("obstacleId"), "")
				if not visual_id.is_empty():
					break
		var object_id := SafeText.text(object_dto.get("id"), "")
		var anchor_key: String = valid_keys[0]
		for key: String in valid_keys:
			var info: Dictionary = result.get(
				key, {"ids": [], "labels": [], "visualId": "", "cellKeys": [], "multiCell": false}
			)
			if not object_id.is_empty() and not info["ids"].has(object_id):
				info["ids"].append(object_id)
			if SafeText.text(info.get("visualId"), "").is_empty():
				info["visualId"] = visual_id
			if valid_keys.size() > 1:
				info["cellKeys"] = valid_keys
				info["multiCell"] = true
			if key == anchor_key:
				info["primaryId"] = object_id
				info["isOverlayAnchor"] = valid_keys.size() > 1
			if key == anchor_key:
				info["labels"].append(label)
				info["label"] = " · ".join(info["labels"])
			result[key] = info
	return result


func _clear_map_overlays() -> void:
	if not is_instance_valid(_map_overlay_layer):
		return
	for child: Node in _map_overlay_layer.get_children():
		_map_overlay_layer.remove_child(child)
		child.queue_free()


func _render_map_overlays(
	revision: int,
	room_groups: Array[Dictionary],
	displayed_cells: Dictionary,
	objects_by_coordinate: Dictionary
) -> void:
	await get_tree().process_frame
	if revision != _case_grid_revision or not is_instance_valid(_map_overlay_layer):
		return
	_clear_map_overlays()
	for key: Variant in objects_by_coordinate:
		var object_info: Dictionary = objects_by_coordinate[key]
		if not bool(object_info.get("isOverlayAnchor", false)):
			continue
		var texture := VISUAL_CATALOG.texture_for(SafeText.text(object_info.get("visualId"), ""))
		if texture == null:
			continue
		var bounds := _map_rect_for_cells(object_info.get("cellKeys", []), displayed_cells)
		if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
			continue
		var object_overlay := TextureRect.new()
		object_overlay.name = "MultiCellObject_%s" % SafeText.text(
			object_info.get("primaryId"), str(key).replace(":", "_")
		).validate_filename()
		object_overlay.texture = texture
		object_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		object_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		object_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		object_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		object_overlay.position = bounds.position + Vector2(2, 2)
		object_overlay.size = bounds.size - Vector2(4, 4)
		object_overlay.z_index = 1
		_map_overlay_layer.add_child(object_overlay)
	for room_group: Dictionary in room_groups:
		var bounds := _map_rect_for_cells(room_group.get("cells", []), displayed_cells)
		if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
			continue
		var room_label := Label.new()
		room_label.name = "RoomLabel_%s" % SafeText.text(room_group.get("id"), "room").validate_filename()
		room_label.text = SafeText.text(room_group.get("name"), "").to_upper()
		room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		room_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		room_label.add_theme_font_size_override("font_size", 11)
		room_label.add_theme_color_override("font_color", INK)
		var label_style := PIXEL_UI_STYLE.flat_panel(Color.WHITE, 5.0)
		label_style.border_color = Color("#2B211B")
		label_style.set_border_width_all(1)
		label_style.set_corner_radius_all(5)
		label_style.anti_aliasing = false
		room_label.add_theme_stylebox_override("normal", label_style)
		room_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label_size := room_label.get_combined_minimum_size()
		var label_width := minf(label_size.x, bounds.size.x - 8)
		var label_height := maxf(18.0, label_size.y)
		room_label.position = Vector2(
			bounds.position.x + (bounds.size.x - label_width) / 2.0,
			maxf(bounds.position.y, bounds.end.y - label_height - 4)
		)
		room_label.size = Vector2(label_width, label_height)
		room_label.z_index = 2
		_map_overlay_layer.add_child(room_label)


func _map_rect_for_cells(cell_values: Variant, displayed_cells: Dictionary) -> Rect2:
	if not cell_values is Array:
		return Rect2()
	var map_transform := _map_overlay_layer.get_global_transform_with_canvas().affine_inverse()
	var result := Rect2()
	var has_bounds := false
	for cell_value: Variant in cell_values:
		var key := ""
		if cell_value is Vector2i:
			var coordinate: Vector2i = cell_value
			key = _coordinate_key(coordinate.x, coordinate.y)
		else:
			key = str(cell_value)
		var cell := displayed_cells.get(key) as Control
		if not is_instance_valid(cell):
			continue
		var global_rect := cell.get_global_rect()
		var top_left := map_transform * global_rect.position
		var bottom_right := map_transform * global_rect.end
		var cell_rect := Rect2(top_left, bottom_right - top_left)
		result = cell_rect if not has_bounds else result.merge(cell_rect)
		has_bounds = true
	return result if has_bounds else Rect2()


func _render_object_legend(
	cells_by_coordinate: Dictionary, objects_by_coordinate: Dictionary
) -> void:
	if not is_instance_valid(_occupiable_legend) or not is_instance_valid(_non_occupiable_legend):
		return
	for legend: HFlowContainer in [_occupiable_legend, _non_occupiable_legend]:
		for child in legend.get_children():
			legend.remove_child(child)
			child.queue_free()
	var seen_occupiable: Dictionary = {}
	var seen_blocked: Dictionary = {}
	for key: Variant in cells_by_coordinate:
		var cell_dto: Variant = cells_by_coordinate[key]
		if not cell_dto is Dictionary:
			continue
		var object_info: Dictionary = objects_by_coordinate.get(key, {})
		if bool(object_info.get("multiCell", false)) and not bool(object_info.get("isOverlayAnchor", false)):
			continue
		var visual_value: Variant = cell_dto.get("visual", {})
		var visual: Dictionary = visual_value if visual_value is Dictionary else {}
		var visual_id := SafeText.text(
			visual.get("obstacleId"), SafeText.text(object_info.get("visualId"), "")
		)
		if object_info.is_empty() and visual_id.is_empty():
			continue
		var item_label := SafeText.text(object_info.get("label"), "")
		if item_label.is_empty():
			item_label = SafeText.text(cell_dto.get("name"), "")
		if item_label.is_empty():
			item_label = tr("BOARD_OBJECT")
		item_label = _object_legend_display_label(item_label, visual_id)
		var unique_key := _object_legend_unique_key(item_label, visual_id)
		var can_occupy := bool(cell_dto.get("occupable", false))
		var seen_group := seen_occupiable if can_occupy else seen_blocked
		if seen_group.has(unique_key):
			continue
		seen_group[unique_key] = true
		var target := _occupiable_legend if can_occupy else _non_occupiable_legend
		_add_object_legend_item(target, item_label, visual_id, can_occupy)
	for legend: HFlowContainer in [_occupiable_legend, _non_occupiable_legend]:
		if legend.get_child_count() == 0:
			var empty_label := Label.new()
			empty_label.text = tr("BOARD_NO_OBJECTS")
			empty_label.add_theme_font_size_override("font_size", 12)
			empty_label.add_theme_color_override("font_color", MUTED)
			legend.add_child(empty_label)


func _object_legend_unique_key(item_label: String, visual_id: String) -> String:
	var normalized_visual_id := visual_id.strip_edges().to_lower()
	if normalized_visual_id in ["obstacle.carpet", "obstacle.carpet.double"]:
		return "carpet"
	if normalized_visual_id in ["obstacle.table", "obstacle.table.double"]:
		return "table"
	var normalized_label := item_label.strip_edges().to_lower()
	if normalized_label == tr("BOARD_OBJECT").strip_edges().to_lower() and not normalized_visual_id.is_empty():
		return normalized_visual_id
	return normalized_label if not normalized_label.is_empty() else normalized_visual_id


func _object_legend_display_label(item_label: String, visual_id: String) -> String:
	var normalized_visual_id := visual_id.strip_edges().to_lower()
	var normalized_label := item_label.strip_edges().to_lower()
	if (
		normalized_visual_id in ["obstacle.table", "obstacle.table.double"]
		or normalized_label.begins_with("mesa ")
		or normalized_label.begins_with("table ")
	):
		return tr("BOARD_TABLE_OBJECT")
	if (
		normalized_visual_id in ["obstacle.carpet", "obstacle.carpet.double"]
		or normalized_label.begins_with("alfombra ")
		or normalized_label.begins_with("rug ")
	):
		return tr("BOARD_CARPET_OBJECT")
	return item_label


func _add_object_legend_item(
	legend: HFlowContainer, item_label: String, visual_id: String, can_occupy: bool
) -> void:
	var item := PanelContainer.new()
	item.custom_minimum_size = Vector2(108, 30)
	item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	item.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(4.0))
	item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item.tooltip_text = item_label
	legend.add_child(item)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	item.add_child(content)
	var icon_texture: Texture2D = VISUAL_CATALOG.texture_for(visual_id)
	if icon_texture != null:
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = icon_texture
		content.add_child(icon)
	else:
		var fallback_icon := Label.new()
		fallback_icon.text = "+" if can_occupy else "×"
		fallback_icon.custom_minimum_size.x = 22
		fallback_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_icon.add_theme_font_size_override("font_size", 17)
		fallback_icon.add_theme_color_override(
			"font_color", Color("#527849") if can_occupy else Color("#A04B3B")
		)
		content.add_child(fallback_icon)
	var label := Label.new()
	label.text = item_label
	label.custom_minimum_size.x = 70
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", INK)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(label)


func _wall_sides_by_coordinate(
	walls_value: Variant,
	rows: int,
	columns: int,
	cells_by_coordinate: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {}
	var seen_edges: Dictionary = {}
	if walls_value is Array:
		for wall_value: Variant in walls_value:
			if not wall_value is Dictionary:
				continue
			var wall: Dictionary = wall_value
			var x := SafeText.integer(wall.get("x"), -1) - _api_x_offset
			var y := SafeText.integer(wall.get("y"), -1) - _api_y_offset
			var side := SafeText.text(wall.get("side"), "").to_upper()
			if (
				x < 0 or x >= columns or y < 0 or y >= rows
				or side not in ["NORTH", "EAST", "SOUTH", "WEST"]
			):
				continue
			_register_wall_side(result, seen_edges, x, y, side)
	for y in range(rows):
		for x in range(columns):
			var key := _coordinate_key(x, y)
			if not cells_by_coordinate.has(key):
				continue
			var room_id := _room_id_for_cell(cells_by_coordinate[key])
			var neighbors: Array[Dictionary] = [
				{"side": "NORTH", "x": x, "y": y - 1},
				{"side": "EAST", "x": x + 1, "y": y},
				{"side": "SOUTH", "x": x, "y": y + 1},
				{"side": "WEST", "x": x - 1, "y": y}
			]
			for neighbor: Dictionary in neighbors:
				var neighbor_x: int = neighbor["x"]
				var neighbor_y: int = neighbor["y"]
				var side: String = neighbor["side"]
				var neighbor_key := _coordinate_key(neighbor_x, neighbor_y)
				var outside_board := (
					neighbor_x < 0 or neighbor_x >= columns
					or neighbor_y < 0 or neighbor_y >= rows
				)
				if outside_board or not cells_by_coordinate.has(neighbor_key):
					_register_wall_side(result, seen_edges, x, y, side)
					continue
				if side not in ["EAST", "SOUTH"]:
					continue
				var neighbor_room_id := _room_id_for_cell(cells_by_coordinate[neighbor_key])
				if room_id != neighbor_room_id:
					_register_wall_side(result, seen_edges, x, y, side)
	return result


func _register_wall_side(
	result: Dictionary, seen_edges: Dictionary, x: int, y: int, side: String
) -> void:
	var edge_key := ""
	match side:
		"NORTH": edge_key = "H:%d:%d" % [x, y]
		"SOUTH": edge_key = "H:%d:%d" % [x, y + 1]
		"WEST": edge_key = "V:%d:%d" % [x, y]
		"EAST": edge_key = "V:%d:%d" % [x + 1, y]
	if seen_edges.has(edge_key):
		return
	seen_edges[edge_key] = true
	var key := _coordinate_key(x, y)
	var sides: Array[String] = []
	for existing_side: Variant in result.get(key, []):
		sides.append(str(existing_side))
	if not sides.has(side):
		sides.append(side)
	result[key] = sides


func _room_id_for_cell(cell_value: Variant) -> String:
	if not cell_value is Dictionary:
		return ""
	var cell: Dictionary = cell_value
	var room_id := SafeText.text(cell.get("roomId"), "")
	if room_id.is_empty() and SafeText.text(cell.get("type"), "") == "ROOM":
		var legacy_name := SafeText.text(cell.get("name"), "")
		if not legacy_name.is_empty():
			room_id = "legacy:" + legacy_name
	return room_id


func _validate_case_dto(dto: Dictionary) -> bool:
	var rows_value: Variant = dto.get("rows")
	var columns_value: Variant = dto.get("columns")
	if not _is_positive_integer(rows_value) or not _is_positive_integer(columns_value):
		return false
	var rows := int(rows_value)
	var columns := int(columns_value)
	var cell_dtos: Variant = dto.get("cells")
	var character_dtos: Variant = dto.get("characters")
	var clue_dtos: Variant = dto.get("clues")
	if (
		not cell_dtos is Array
		or not character_dtos is Array
		or character_dtos.is_empty()
		or not clue_dtos is Array
	):
		return false
	var cells_array: Array = cell_dtos
	var characters_array: Array = character_dtos
	if not _validate_case_cells(cells_array, rows, columns):
		return false
	return _validate_case_characters(characters_array)


func _validate_case_cells(cell_dtos: Array, rows: int, columns: int) -> bool:
	if cell_dtos.size() != rows * columns:
		return false
	var min_x := columns
	var min_y := rows
	var max_x := -1
	var max_y := -1
	for cell_dto: Variant in cell_dtos:
		if (
			not cell_dto is Dictionary
			or not _is_integer_value(cell_dto.get("x"))
			or not _is_integer_value(cell_dto.get("y"))
			or typeof(cell_dto.get("occupable")) != TYPE_BOOL
		):
			return false
		var x := int(cell_dto["x"])
		var y := int(cell_dto["y"])
		min_x = mini(min_x, x)
		min_y = mini(min_y, y)
		max_x = maxi(max_x, x)
		max_y = maxi(max_y, y)

	_api_x_offset = 0 if min_x == 0 else 1 if min_x == 1 else -1
	_api_y_offset = 0 if min_y == 0 else 1 if min_y == 1 else -1
	if (
		_api_x_offset < 0
		or _api_y_offset < 0
		or max_x - _api_x_offset != columns - 1
		or max_y - _api_y_offset != rows - 1
	):
		return false

	var coordinates: Dictionary = {}
	for cell_dto: Dictionary in cell_dtos:
		var x := int(cell_dto["x"]) - _api_x_offset
		var y := int(cell_dto["y"]) - _api_y_offset
		if x < 0 or x >= columns or y < 0 or y >= rows:
			return false
		var key := _coordinate_key(x, y)
		if coordinates.has(key):
			return false
		coordinates[key] = true
	return coordinates.size() == rows * columns


func _validate_case_characters(character_dtos: Array) -> bool:
	var character_ids: Dictionary = {}
	for character_dto: Variant in character_dtos:
		if not character_dto is Dictionary:
			return false
		var character_id := SafeText.text(character_dto.get("id"), "")
		if character_id.is_empty() or SafeText.text(character_dto.get("name"), "").is_empty():
			return false
		if character_ids.has(character_id):
			return false
		character_ids[character_id] = true
	return true


func _is_positive_integer(value: Variant) -> bool:
	return _is_integer_value(value) and int(value) > 0


func _is_integer_value(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_INT
		or (typeof(value) == TYPE_FLOAT and float(value) == floorf(float(value)))
	)


func _build_character_cards(character_dtos: Variant) -> void:
	for child in _characters.get_children():
		child.queue_free()
	if not character_dtos is Array:
		_status.text = tr("BOARD_INVALID_CHARACTERS")
		return
	for character_dto: Variant in character_dtos:
		if not character_dto is Dictionary:
			continue
		var card := CHARACTER_CARD_SCENE.instantiate() as DeathDokuCharacterCard
		card.setup(character_dto)
		card.set_case_clue(_character_clue_for_id(SafeText.text(character_dto.get("id"), "")))
		card.pressed.connect(_on_character_card_pressed.bind(card))
		_characters.add_child(card)
		card.set_selected(SafeText.text(selected_character.get("id"), "") == SafeText.text(character_dto.get("id"), ""))


func _build_clues(clue_dtos: Variant) -> void:
	_clue_data = clue_dtos.duplicate(true) if clue_dtos is Array else []
	_render_clues()


func _on_character_card_pressed(card: DeathDokuCharacterCard) -> void:
	AudioManager.play_effect("character_select")
	if SafeText.text(selected_character.get("id"), "") == SafeText.text(card.character_data.get("id"), ""):
		selected_character.clear()
	else:
		selected_character = card.character_data.duplicate(true)
	for child in _characters.get_children():
		if child is DeathDokuCharacterCard:
			child.set_selected(child == card and not selected_character.is_empty())
	_render_clues()
	_status.text = tr("BOARD_CHARACTER_SELECTED") if not selected_character.is_empty() else tr("BOARD_READY")


func _render_clues() -> void:
	for child in _clues.get_children():
		child.queue_free()
	var visible_count := 0
	for clue_value: Variant in _clue_data:
		if not clue_value is Dictionary:
			continue
		var clue: Dictionary = clue_value
		var scope := SafeText.text(clue.get("scope"), "GENERAL").to_upper()
		var character_id := SafeText.text(clue.get("characterId"), "")
		if scope == "CHARACTER" and not character_id.is_empty():
			continue
		var clue_text := SafeText.text(clue.get("text"), "")
		if clue_text.is_empty():
			continue
		_add_clue_card("%s · %s" % [tr("BOARD_CLUE_GENERAL"), clue_text])
		visible_count += 1
	for hint: Dictionary in _hint_history:
		_add_clue_card(
			"%s %d · %s" % [
				tr("BOARD_HINT_LEVEL"),
				int(hint.get("level", 0)),
				SafeText.text(hint.get("text"), "")
			]
		)
		visible_count += 1
	if visible_count == 0:
		var empty_label := Label.new()
		empty_label.text = tr("BOARD_NO_CLUES")
		empty_label.add_theme_color_override("font_color", MUTED)
		_clues.add_child(empty_label)


func _character_clue_for_id(character_id: String) -> String:
	var associated_clues: Array[String] = []
	for clue_value: Variant in _clue_data:
		if not clue_value is Dictionary:
			continue
		var clue: Dictionary = clue_value
		if (
			SafeText.text(clue.get("scope"), "").to_upper() == "CHARACTER"
			and SafeText.text(clue.get("characterId"), "") == character_id
		):
			var clue_text := SafeText.text(clue.get("text"), "")
			if not clue_text.is_empty():
				associated_clues.append(clue_text)
	return "\n".join(associated_clues)


func _add_clue_card(text: String) -> void:
	var card := PanelContainer.new()
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(8.0))
	_clues.add_child(card)
	var clue_label := Label.new()
	clue_label.text = text
	clue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clue_label.add_theme_font_size_override("font_size", 14)
	clue_label.add_theme_color_override("font_color", INK)
	card.add_child(clue_label)


func assign_character(cell: DeathDokuBoardCell, character: Dictionary) -> bool:
	if _timed_out or _versus_waiting or _versus_case_pending:
		return false
	var dragged_character_id := SafeText.text(character.get("id"), "")
	if dragged_character_id.is_empty():
		_status.text = tr("BOARD_CHARACTER_ID_MISSING")
		return false
	if draft_mode:
		if not can_place_character(cell, dragged_character_id):
			return false
		var draft_name := SafeText.text(character.get("name"), tr("CHARACTER_UNKNOWN"))
		if cell.empty_marked:
			cell.set_empty_mark(false)
		var added_candidate := cell.add_candidate_mark(draft_name)
		if added_candidate:
			AudioManager.play_effect("board_place")
		return added_candidate
	if not cell.occupable:
		return false
	if not _position_state.place(dragged_character_id, cell.cell_x, cell.cell_y):
		_status.text = tr("BOARD_CELL_OCCUPIED")
		return false
	cell.clear_marks()
	var character_name := SafeText.text(character.get("name"), tr("CHARACTER_UNKNOWN"))
	_sync_position_views()
	cell.set_character(dragged_character_id, character_name)
	if auto_x_mode:
		_mark_auto_x_for_row_and_column(cell)
	_animate_cell(cell, GOLD)
	AudioManager.play_effect("board_place")
	_send_versus_progress()
	return true


func can_place_character(cell: DeathDokuBoardCell, character_id: String) -> bool:
	if _timed_out:
		return false
	if erase_mode:
		return false
	if draft_mode:
		return (
			cell.occupable
			and cell.character_id.is_empty()
			and not _character_by_id(character_id).is_empty()
		)
	return _position_state.can_place(character_id, cell.cell_x, cell.cell_y)


func _on_mark_mode_toggled(enabled: bool) -> void:
	mark_mode = enabled
	AudioManager.play_effect("ui_toggle")
	if enabled:
		_disable_other_cell_modes("x")
	_status.text = tr("BOARD_CANDIDATE_HINT") if enabled else tr("BOARD_READY")


func _on_draft_mode_toggled(enabled: bool) -> void:
	draft_mode = enabled
	AudioManager.play_effect("ui_toggle")
	if enabled:
		_disable_other_cell_modes("draft")
	_status.text = tr("BOARD_DRAFT_STATUS") if enabled else tr("BOARD_READY")


func _on_erase_mode_toggled(enabled: bool) -> void:
	erase_mode = enabled
	AudioManager.play_effect("ui_toggle")
	if enabled:
		_disable_other_cell_modes("erase")
	_status.text = tr("BOARD_ERASE_STATUS") if enabled else tr("BOARD_READY")


func _disable_other_cell_modes(active_mode: String) -> void:
	if active_mode != "x":
		mark_mode = false
		if is_instance_valid(_mark_toggle):
			_mark_toggle.set_pressed_no_signal(false)
	if active_mode != "draft":
		draft_mode = false
		if is_instance_valid(_draft_toggle):
			_draft_toggle.set_pressed_no_signal(false)
	if active_mode != "erase":
		erase_mode = false
		if is_instance_valid(_erase_toggle):
			_erase_toggle.set_pressed_no_signal(false)


func _on_auto_x_toggled(enabled: bool) -> void:
	auto_x_mode = enabled
	AudioManager.play_effect("ui_toggle")
	_status.text = tr("BOARD_AUTO_X_STATUS") if enabled else tr("BOARD_READY")


func _mark_auto_x_for_row_and_column(placed_cell: DeathDokuBoardCell) -> void:
	for cell in cells:
		if (
			cell == placed_cell
			or not cell.occupable
			or not cell.character_id.is_empty()
			or cell.empty_marked
		):
			continue
		if cell.cell_x == placed_cell.cell_x or cell.cell_y == placed_cell.cell_y:
			cell.set_empty_mark(true)


func _on_cell_pressed(cell: DeathDokuBoardCell) -> void:
	if _timed_out or _versus_waiting or _versus_case_pending:
		return
	selected_cell = cell
	if erase_mode:
		var removed_character := not cell.character_id.is_empty()
		var removed_mark := cell.empty_marked or not cell.candidates.is_empty()
		if removed_character:
			_position_state.remove_at(cell.cell_x, cell.cell_y)
			cell.clear_character()
			_send_versus_progress()
		cell.clear_marks()
		if removed_character:
			_animate_cell(cell, GOLD)
		if removed_character or removed_mark:
			AudioManager.play_effect("board_remove")
		return
	if mark_mode:
		if not cell.toggle_empty_mark():
			_status.text = tr("BOARD_MARK_X_UNAVAILABLE")
			return
		_animate_cell(cell, GOLD)
		AudioManager.play_effect("board_place")
		return
	if not selected_character.is_empty():
		assign_character(cell, selected_character)
		return
	if not cell.character_id.is_empty():
		_position_state.remove_at(cell.cell_x, cell.cell_y)
		cell.clear_character()
		AudioManager.play_effect("board_remove")
		_send_versus_progress()


func _sync_position_views() -> void:
	for cell in cells:
		cell.clear_character()
	var payload: Dictionary = _position_state.export_payload()
	for position: Dictionary in payload.get("positions", []):
		var character_id := SafeText.text(position.get("characterId"), "")
		var target := _cell_at(int(position.get("x", -1)), int(position.get("y", -1)))
		if target == null:
			continue
		var character := _character_by_id(character_id)
		if character.is_empty():
			continue
		target.set_character(
			character_id,
			SafeText.text(character.get("name"), tr("CHARACTER_UNKNOWN"))
		)


func _cell_at(x: int, y: int) -> DeathDokuBoardCell:
	for cell in cells:
		if cell.cell_x == x and cell.cell_y == y:
			return cell
	return null


func _character_by_id(character_id: String) -> Dictionary:
	for value: Variant in case_data.get("characters", []):
		if value is Dictionary and SafeText.text(value.get("id"), "") == character_id:
			return value
	return {}


func _validate_solution() -> void:
	if _session_ended or _timed_out or case_data.is_empty() or _request_started or _tutorial_completed:
		return
	if APIService.selected_mode == "versus" and (_versus_waiting or _versus_case_pending):
		return
	if _is_local_tutorial():
		_validate_tutorial_solution()
		return
	if _positions_for_api().is_empty():
		_status.text = tr("BOARD_PLACE_CHARACTER_BEFORE_VALIDATE")
		return
	_request_started = true
	_set_validation_pending(true)
	APIService.set_retry_action(Callable(self, "_retry_validation"))
	_status.text = tr("BOARD_CHECKING")
	if APIService.selected_mode == "versus":
		_versus_status_label.text = tr("BOARD_DEDUCTION_SENT")
	if APIService.selected_mode == "versus":
		if versus_match_id.is_empty():
			_request_started = false
			_set_validation_pending(false)
			APIService.clear_retry_action()
			_status.text = tr("BOARD_WAITING_FOR_MATCH")
			return
		APIService.submit_versus_solution(versus_match_id, _solution_payload())
	elif APIService.selected_mode == "classic":
		if APIService.classic_match_id.is_empty():
			_request_started = false
			_set_validation_pending(false)
			APIService.clear_retry_action()
			_status.text = tr("BOARD_WAITING_FOR_MATCH")
			return
		classic_attempt_id = APIService.submit_classic_attempt(
			APIService.classic_match_id, _positions_for_api(), classic_attempt_id
		)
	elif APIService.selected_mode == "timed":
		if (
			timed_match_id.is_empty()
			or APIService.access_token.is_empty()
			or APIService.offline_mode
		):
			_request_started = false
			_set_validation_pending(false)
			APIService.clear_retry_action()
			_status.text = tr("OFFLINE_DEMO_STATUS")
			return
		_result_open = true
		APIService.finish_timed_match(timed_match_id, _solution_payload())
	else:
		_request_started = false
		_set_validation_pending(false)
		APIService.clear_retry_action()
		_status.text = tr("BOARD_CASE_INVALID")


func _is_local_tutorial() -> bool:
	return SafeText.text(case_data.get("id"), "") == OfflineDemoCase.CASE_ID


func _validate_tutorial_solution() -> void:
	var solution_value: Variant = case_data.get("solution")
	if not solution_value is Dictionary:
		_status.text = tr("TUTORIAL_SOLUTION_INVALID")
		UIManager.show_toast(_status.text, "error")
		return
	var solution: Dictionary = solution_value
	var expected_value: Variant = solution.get("positions")
	var murderer_id := SafeText.text(solution.get("murderer_id"), "")
	if not expected_value is Array or murderer_id.is_empty():
		_status.text = tr("TUTORIAL_SOLUTION_INVALID")
		UIManager.show_toast(_status.text, "error")
		return
	var expected_positions: Dictionary = {}
	for position_value: Variant in expected_value:
		if (
			not position_value is Dictionary
			or not _is_integer_value(position_value.get("x"))
			or not _is_integer_value(position_value.get("y"))
		):
			_status.text = tr("TUTORIAL_SOLUTION_INVALID")
			UIManager.show_toast(_status.text, "error")
			return
		var character_id := SafeText.text(position_value.get("characterId"), "")
		if character_id.is_empty() or expected_positions.has(character_id):
			_status.text = tr("TUTORIAL_SOLUTION_INVALID")
			UIManager.show_toast(_status.text, "error")
			return
		expected_positions[character_id] = _coordinate_key(
			int(position_value["x"]), int(position_value["y"])
		)
	if expected_positions.size() != case_data.get("characters", []).size():
		_status.text = tr("TUTORIAL_SOLUTION_INVALID")
		UIManager.show_toast(_status.text, "error")
		return
	if _character_by_id(murderer_id).is_empty():
		_status.text = tr("TUTORIAL_SOLUTION_INVALID")
		UIManager.show_toast(_status.text, "error")
		return

	var placed_positions: Dictionary = {}
	for position: Dictionary in positions:
		placed_positions[SafeText.text(position.get("characterId"), "")] = _coordinate_key(
			int(position.get("x", -1)), int(position.get("y", -1))
		)
	var correct_count := 0
	for character_id: String in expected_positions:
		var is_correct: bool = (
			placed_positions.has(character_id)
			and placed_positions[character_id] == expected_positions[character_id]
		)
		if is_correct:
			correct_count += 1
		for cell in cells:
			if cell.character_id == character_id:
				cell.set_tutorial_checked(is_correct)
				break

	if correct_count != expected_positions.size():
		AudioManager.play_effect("incorrect_answer")
		_status.text = tr("BOARD_TUTORIAL_PROGRESS") % [correct_count, expected_positions.size()]
		return

	AudioManager.play_effect("victory")
	_tutorial_completed = true
	case_data["tutorialCompleted"] = true
	is_tutorial_mode = true
	LocalPlayerData.mark_tutorial_completed()
	if APIService.has_session():
		APIService.set_tutorial_completed(true)
	LocalPlayerData.record_game(
		{
			"caseId": SafeText.text(case_data.get("id"), OfflineDemoCase.CASE_ID),
			"title": SafeText.text(case_data.get("title"), tr("TUTORIAL_TITLE")),
			"mode": "tutorial",
			"result": "WON",
			"won": true,
			"timeSeconds": elapsed_seconds,
			"timestamp": int(Time.get_unix_time_from_system())
		}
	)
	_status.text = tr("TUTORIAL_COMPLETE_STATUS")
	_show_tutorial_completion(murderer_id)


func _show_tutorial_completion(murderer_id: String) -> void:
	var murderer := _character_by_id(murderer_id)
	var victim: Dictionary = {}
	for character_value: Variant in case_data.get("characters", []):
		if (
			character_value is Dictionary
			and (
				bool(character_value.get("is_victim", false))
				or SafeText.text(character_value.get("role"), "").to_upper() == "VICTIM"
			)
		):
			victim = character_value
			break
	if murderer.is_empty() or victim.is_empty():
		_status.text = tr("TUTORIAL_SOLUTION_INVALID")
		UIManager.show_toast(_status.text, "error")
		return
	var dialog := Window.new()
	dialog.name = "TutorialCompletionDialog"
	dialog.title = tr("TUTORIAL_COMPLETE_TITLE")
	dialog.size = Vector2i(380, 260)
	dialog.min_size = Vector2i(340, 240)
	dialog.unresizable = true
	dialog.borderless = true
	dialog.transient = true
	dialog.exclusive = true
	dialog.theme = PIXEL_UI_STYLE.ui_theme()
	dialog.close_requested.connect(
		func():
			_result_open = false
			dialog.queue_free()
	)
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame_style := PIXEL_UI_STYLE.flat_panel(
		Color("#FAF6EC"), 14.0, Color("#8A6B3B"), Vector2(4.0, 4.0)
	)
	frame_style.set_border_width_all(3)
	frame_style.anti_aliasing = false
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dialog.add_child(frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	frame.add_child(content)
	var heading := Label.new()
	heading.text = tr("TUTORIAL_COMPLETE_TITLE")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", INK)
	content.add_child(heading)
	var portraits := HBoxContainer.new()
	portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	portraits.add_theme_constant_override("separation", 20)
	content.add_child(portraits)
	_add_tutorial_result_character(portraits, murderer, tr("TUTORIAL_RESULT_CULPRIT"))
	_add_tutorial_result_character(portraits, victim, tr("CHARACTER_VICTIM"))
	var close_button := _button(tr("UI_CLOSE"))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(
		func():
			_result_open = false
			dialog.queue_free()
	)
	content.add_child(close_button)
	add_child(dialog)
	_tutorial_result_dialog = dialog
	_result_open = true
	dialog.popup_centered()
	UIManager.show_toast(tr("TUTORIAL_COMPLETE_STATUS"), "success")


func _add_tutorial_result_character(parent: HBoxContainer, character: Dictionary, role: String) -> void:
	var card := VBoxContainer.new()
	card.custom_minimum_size.x = 112
	card.add_theme_constant_override("separation", 4)
	parent.add_child(card)
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(72, 72)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.texture = DeathDokuCharacterCard.portrait_for(
		SafeText.text(character.get("id"), ""),
		SafeText.text(character.get("texturePath"), SafeText.text(character.get("texture_path"), "")),
		SafeText.text(character.get("visualId"), "")
	)
	card.add_child(portrait)
	var name_label := Label.new()
	name_label.text = SafeText.text(character.get("name"), tr("CHARACTER_UNKNOWN"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", INK)
	card.add_child(name_label)
	var role_label := Label.new()
	role_label.text = role
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_label.add_theme_font_size_override("font_size", 12)
	role_label.add_theme_color_override("font_color", MUTED)
	card.add_child(role_label)


func _on_classic_match_created(match_data: Dictionary) -> void:
	if _session_ended:
		return
	APIService.classic_match_id = SafeText.text(match_data.get("matchId"), "")
	if APIService.classic_match_id.is_empty():
		_status.text = tr("BOARD_CASE_INVALID")
		return
	_status.text = tr("BOARD_READY")


func _on_classic_attempt_finished(result: Dictionary) -> void:
	if _session_ended:
		return
	_request_started = false
	var valid := bool(result.get("valid", false))
	var status := SafeText.text(result.get("status"), "")
	if valid and status.to_upper() == "FINISHED":
		APIService.clear_retry_action()
		var final_result := {
			"won": true,
			"timeSeconds": elapsed_seconds,
			"xpDelta": SafeText.integer(result.get("xpDelta"), 0),
			"sagaStatus": SafeText.text(result.get("sagaStatus"), "PENDING"),
		}
		if final_result["sagaStatus"] == "PENDING":
			_begin_saga_wait(APIService.classic_match_id, final_result)
		else:
			_show_result(true, final_result)
		classic_attempt_id = ""
		return
	APIService.clear_retry_action()
	_set_validation_pending(false)
	classic_attempt_id = ""
	if not valid:
		AudioManager.play_effect("incorrect_answer")
		_status.text = tr("BOARD_NOT_SOLVED")
		for cell in cells:
				if not cell.character_id.is_empty():
					_animate_cell(cell, ACCENT_RED)
	else:
		AudioManager.play_effect("correct_answer")
		_status.text = tr("BOARD_READY")


func _request_hint() -> void:
	if _session_ended or _timed_out or case_data.is_empty() or _hint_request_in_flight:
		return
	if _max_hint_level >= 0 and hint_level > _max_hint_level:
		if is_instance_valid(_hint_button):
			_hint_button.disabled = true
		_status.text = (
			tr("BOARD_TIMED_NO_HINTS")
			if _max_hint_level == 0
			else tr("BOARD_HINTS_EXHAUSTED") % _max_hint_level
		)
		return
	_hint_request_in_flight = true
	_pending_hint_level = hint_level
	if is_instance_valid(_hint_button):
		_hint_button.disabled = true
	_status.text = tr("BOARD_HINT_LOADING")
	if _is_local_tutorial():
		var local_hints: Variant = case_data.get("hints", [])
		if local_hints is Array and _pending_hint_level <= local_hints.size():
			var local_hint: Variant = local_hints[_pending_hint_level - 1]
			if local_hint is Dictionary:
				_on_hint_received(local_hint)
				return
		_hint_request_in_flight = false
		_pending_hint_level = 0
		_max_hint_level = local_hints.size() if local_hints is Array else 0
		if is_instance_valid(_hint_button):
			_hint_button.disabled = true
		_status.text = tr("BOARD_HINTS_EXHAUSTED") % _max_hint_level
		return
	APIService.request_case_hint(SafeText.text(case_data.get("id"), ""), _pending_hint_level)


func _on_hint_received(hint: Dictionary) -> void:
	if _session_ended:
		return
	_hint_request_in_flight = false
	AudioManager.play_effect("hint")
	var hint_text := SafeText.text(hint.get("text"), "")
	var level := SafeText.integer(hint.get("level"), maxi(1, _pending_hint_level))
	_pending_hint_level = 0
	if not hint_text.is_empty():
		var exists := false
		for current: Dictionary in _hint_history:
			if int(current.get("level", 0)) == level:
				exists = true
				break
		if not exists:
			_hint_history.append({"level": level, "text": hint_text})
			hint_level = maxi(hint_level, level + 1)
		_hint_history.sort_custom(func(left: Dictionary, right: Dictionary): return int(left.get("level", 0)) < int(right.get("level", 0)))
		_render_clues()
	if is_instance_valid(_hint_button):
		_hint_button.disabled = _max_hint_level >= 0 and hint_level > _max_hint_level
	_status.text = hint_text if not hint_text.is_empty() else tr("BOARD_HINT_READY")
	UIManager.show_toast(tr("BOARD_HINT_READY"), "hint")


func _on_timed_match_created(match_data: Dictionary) -> void:
	if _session_ended:
		return
	timed_match_id = SafeText.text(match_data.get("matchId"), "")
	if timed_match_id.is_empty():
		APIService.api_error.emit(0, "La partida contrarreloj no devolvió matchId.")
		return
	_timed_match_started = true
	_countdown_audio_played = false
	var started_unix := SafeText.integer(match_data.get("startedAt"), 0)
	_timed_deadline_unix = SafeText.integer(match_data.get("deadline"), 0)
	if started_unix > 0 and _timed_deadline_unix > started_unix:
		_server_clock_offset = float(started_unix - Time.get_unix_time_from_system())
	_status.text = tr("BOARD_TIMED_STARTED")


func _finish_timed_match() -> void:
	if _session_ended or _timed_out:
		return
	AudioManager.play_effect("time_expired")
	_timed_out = true
	_result_open = true
	_request_started = false
	_timed_match_started = false
	_update_timer()
	_lock_board_interaction()
	_show_pixel_modal(
		tr("BOARD_TIMEOUT_TITLE"),
		tr("BOARD_TIMEOUT_BODY"),
		[
			{"text": tr("BOARD_TIMEOUT_RETRY"), "action": _retry_board, "primary": true},
			{"text": tr("BOARD_RETURN_MENU"), "action": _return_to_main_menu, "primary": false}
		]
	)


func _on_timed_match_finished(result: Dictionary) -> void:
	if _session_ended or _timed_out:
		return
	_request_started = false
	_timed_match_started = false
	APIService.clear_retry_action()
	if SafeText.text(result.get("sagaStatus"), "PENDING") == "PENDING":
		_begin_saga_wait(timed_match_id, result)
	else:
		_show_result(bool(result.get("won", false)), result)


func _on_open_matches_loaded(matches: Array) -> void:
	if _session_ended or APIService.selected_mode != "versus":
		return
	_versus_search_in_flight = false
	_versus_retry_elapsed = 0.0
	if _cancel_versus_when_created:
		_cancel_versus_when_created = false
		_hide_versus_waiting()
		_return_to_main_menu()
		return
	var own_match_is_waiting := false
	for match_dto: Variant in matches:
		if (
			match_dto is Dictionary
			and SafeText.text(match_dto.get("matchId"), "") == versus_match_id
			and not versus_match_id.is_empty()
		):
			own_match_is_waiting = true
			break
	if not versus_match_id.is_empty():
		if own_match_is_waiting:
			_status.text = tr("BOARD_WAITING_FOR_OPPONENT")
			_show_versus_waiting("BOARD_WAITING_FOR_OPPONENT")
		elif _versus_waiting:
			_versus_waiting = false
			_versus_case_pending = true
			_status.text = tr("BOARD_LOADING_CASE")
			_show_versus_waiting("BOARD_JOINING_MATCH")
			APIService.load_versus_progress(versus_match_id)
		return
	# Recover a room whose create response was lost. Never try to join our own room.
	for match_dto: Variant in matches:
		if (
			match_dto is Dictionary
			and SafeText.text(match_dto.get("player1"), "") == APIService.current_user_id
			and SafeText.text(match_dto.get("status"), "").to_upper() == "WAITING"
		):
			_on_versus_match_ready(match_dto)
			return
	for match_dto: Variant in matches:
		if not match_dto is Dictionary:
			continue
		var candidate_id := SafeText.text(match_dto.get("matchId"), "")
		if candidate_id.is_empty() or _versus_skipped_matches.has(candidate_id):
			continue
		_versus_case_pending = true
		_versus_joining_match_id = candidate_id
		_show_versus_waiting("BOARD_JOINING_MATCH")
		APIService.join_versus_match(candidate_id)
		_status.text = tr("BOARD_JOINING_MATCH")
		return
	if versus_match_id.is_empty():
		if _versus_creation_in_flight:
			return
		_versus_case_pending = true
		_versus_creation_in_flight = true
		_show_versus_waiting("BOARD_CREATING_MATCH")
		APIService.create_versus_match()
		_status.text = tr("BOARD_CREATING_MATCH")


func _on_versus_match_ready(match_data: Dictionary) -> void:
	if _session_ended:
		return
	_versus_creation_in_flight = false
	_versus_search_in_flight = false
	_versus_retry_elapsed = 0.0
	versus_match_id = SafeText.text(match_data.get("matchId"), versus_match_id)
	_versus_joining_match_id = ""
	_versus_waiting = SafeText.text(match_data.get("status"), "").to_upper() == "WAITING"
	if _versus_waiting:
		APIService.versus_queue_active = true
		_versus_case_pending = false
		_status.text = tr("BOARD_WAITING_FOR_OPPONENT")
		_show_versus_waiting("BOARD_WAITING_FOR_OPPONENT")
		if _cancel_versus_when_created:
			_cancel_versus_waiting()
	else:
		APIService.versus_queue_active = false
		if _cancel_versus_when_created:
			_cancel_versus_when_created = false
			_hide_versus_waiting()
			_return_to_main_menu()
			return
		_versus_opponent_name = SafeText.text(
			match_data.get("player1Name")
			if SafeText.text(match_data.get("player1"), "") == APIService.current_user_id
			else match_data.get("player2Name"),
			tr("BOARD_VERSUS_OPPONENT")
		)
		_show_versus_connected(_versus_opponent_name)
		_versus_case_pending = true
		_adopt_versus_case(SafeText.text(match_data.get("caseId"), ""))


func _adopt_versus_case(case_id: String) -> void:
	if case_id.is_empty():
		_status.text = tr("BOARD_CASE_INVALID")
		return
	APIService.start_versus_progress_stream(versus_match_id)
	if case_id == _rendered_case_id:
		_versus_case_pending = false
		_versus_waiting = false
		_versus_pending_case_id = ""
		_status.text = tr("BOARD_VERSUS_READY")
		_versus_status_label.text = _versus_opponent_name
		_show_versus_connected(_versus_opponent_name)
		_send_versus_progress()
		return
	if case_id == _versus_pending_case_id:
		return
	_versus_case_pending = true
	_versus_waiting = false
	_versus_pending_case_id = case_id
	case_data["id"] = case_id
	APIService.selected_case = case_data.duplicate(true)
	_status.text = tr("BOARD_LOADING_CASE")
	APIService.load_case(case_id)


func _send_versus_progress() -> void:
	if (
		_session_ended
		or APIService.selected_mode != "versus"
		or versus_match_id.is_empty()
		or _versus_waiting
		or _versus_case_pending
	):
		return
	_versus_status_label.text = tr("BOARD_RIVAL_INVESTIGATING")
	var occupable_cells := 0
	for cell in cells:
		if cell.occupable:
			occupable_cells += 1
	var progress := float(positions.size()) / float(maxi(1, occupable_cells))
	APIService.update_versus_progress(versus_match_id, progress)


func _on_versus_progress_received(progress: Dictionary) -> void:
	if _session_ended:
		return
	var case_id := SafeText.text(progress.get("caseId"), "")
	if case_id.is_empty():
		_status.text = tr("BOARD_CASE_INVALID")
		return
	if case_id != _rendered_case_id:
		_adopt_versus_case(case_id)
		return
	_versus_case_pending = false
	_versus_waiting = false
	_versus_pending_case_id = ""
	_versus_opponent_name = SafeText.text(
		progress.get("opponentName"), tr("BOARD_VERSUS_OPPONENT")
	)
	_status.text = tr("BOARD_VERSUS_READY")
	_opponent_progress.value = clampf(SafeText.number(progress.get("rival"), 0.0), 0.0, 1.0)
	_versus_status_label.text = "%s %d%%" % [
		_versus_opponent_name, roundi(_opponent_progress.value * 100.0)
	]
	_hide_versus_waiting()


func _on_versus_result_received(result: Dictionary) -> void:
	if _session_ended:
		return
	APIService.stop_versus_progress_stream()
	_request_started = false
	APIService.clear_retry_action()
	_versus_status_label.text = tr("BOARD_DEDUCTION_SENT")
	if SafeText.text(result.get("sagaStatus"), "PENDING") == "PENDING":
		_begin_saga_wait(versus_match_id, result)
	else:
		_show_result(
			SafeText.text(result.get("winnerId"), "") == SafeText.text(result.get("userId"), ""),
			result
		)


func _begin_saga_wait(match_id: String, result: Dictionary) -> void:
	if match_id.is_empty():
		_status.text = tr("BOARD_SAGA_UNAVAILABLE")
		_show_result(bool(result.get("won", false)), result)
		return
	_pending_saga_result = result.duplicate(true)
	_saga_match_id = match_id
	_saga_poll_elapsed = 1.5
	_saga_request_in_flight = true
	_result_open = true
	_status.text = tr("BOARD_SAGA_PENDING")
	_set_validation_pending(true)
	APIService.load_match_saga_status(match_id)


func _on_match_saga_status_received(saga: Dictionary) -> void:
	_saga_request_in_flight = false
	if SafeText.text(saga.get("matchId"), "") != _saga_match_id:
		return
	match SafeText.text(saga.get("status"), "").to_upper():
		"PENDING":
			_status.text = tr("BOARD_SAGA_PENDING")
		"CONFIRMED":
			_merge_versus_saga_result(saga)
			var results: Variant = saga.get("results", [])
			if results is Array:
				for player_result: Variant in results:
					if (
						player_result is Dictionary
						and SafeText.text(player_result.get("userId"), "") == APIService.current_user_id
					):
						_pending_saga_result["xpDelta"] = SafeText.integer(
							player_result.get("xpDelta"),
							SafeText.integer(_pending_saga_result.get("xpDelta"), 0)
						)
						_pending_saga_result["firstWinRewarded"] = bool(
							player_result.get("firstWinRewarded", false)
						)
			_pending_saga_result["sagaStatus"] = "CONFIRMED"
			_pending_saga_result["sagaUpdatedAt"] = saga.get("updatedAt")
			_saga_match_id = ""
			_saga_request_in_flight = false
			_set_validation_pending(false)
			_show_result(bool(_pending_saga_result.get("won", false)), _pending_saga_result)
		"CANCELLED":
			_merge_versus_saga_result(saga)
			_pending_saga_result["sagaStatus"] = "CANCELLED"
			_saga_match_id = ""
			_saga_request_in_flight = false
			_set_validation_pending(false)
			_status.text = tr("BOARD_SAGA_CANCELLED")
			_show_result(bool(_pending_saga_result.get("won", false)), _pending_saga_result)


func _merge_versus_saga_result(saga: Dictionary) -> void:
	if APIService.selected_mode != "versus":
		return
	for key in [
		"caseId",
		"winnerId",
		"winnerName",
		"player1",
		"player2",
		"player1Name",
		"player2Name",
		"timeSeconds",
		"playerTimes",
		"solution"
	]:
		if saga.has(key):
			_pending_saga_result[key] = saga[key]


func _on_api_error(status_code: int, message: String) -> void:
	if _hint_request_in_flight:
		_hint_request_in_flight = false
		var failed_level := _pending_hint_level
		_pending_hint_level = 0
		if is_instance_valid(_hint_button):
			_hint_button.disabled = false
		if status_code == 404 and message.contains("Niveles disponibles"):
			var regex := RegEx.new()
			regex.compile("Niveles disponibles: 1 a (\\d+)")
			var match_result := regex.search(message)
			if match_result != null:
				_max_hint_level = int(match_result.get_string(1))
				if failed_level > _max_hint_level:
					if is_instance_valid(_hint_button):
						_hint_button.disabled = true
					_status.text = (
						tr("BOARD_TIMED_NO_HINTS")
						if _max_hint_level == 0
						else tr("BOARD_HINTS_EXHAUSTED") % _max_hint_level
					)
					return
	if APIService.selected_mode == "versus":
		_versus_search_in_flight = false
		_versus_creation_in_flight = false
	if _cancel_versus_when_created:
		_cancel_versus_when_created = false
		_hide_versus_waiting()
		_return_to_main_menu()
		return
	if (
		APIService.selected_mode == "versus"
		and case_data.is_empty()
		and status_code in [401, 403]
	):
		_versus_case_pending = false
		_hide_versus_waiting()
		_status.text = tr("ERROR_SESSION_EXPIRED")
		APIService.versus_queue_active = false
		return
	if _versus_cancel_in_flight:
		_versus_cancel_in_flight = false
		if status_code == 409:
			_versus_waiting = false
			_hide_versus_waiting()
			APIService.load_versus_progress(versus_match_id)
		else:
			_waiting_cancel_button.disabled = false
			_waiting_state_key = "BOARD_WAITING_FOR_OPPONENT"
			_waiting_message.text = tr(_waiting_state_key)
		return
	if _request_started:
		_request_started = false
		_set_validation_pending(false)
		if status_code != 0 and status_code < 500:
			APIService.clear_retry_action()
		if APIService.selected_mode == "timed" and not _timed_out:
			_result_open = false
	if APIService.selected_mode == "versus" and status_code == 409:
		if not _versus_joining_match_id.is_empty():
			_versus_skipped_matches[_versus_joining_match_id] = true
			_versus_joining_match_id = ""
			_versus_case_pending = false
			_versus_pending_case_id = ""
			_status.text = message
			_show_versus_waiting("BOARD_WAITING_FOR_MATCH")
			_request_versus_matches()
			return
		_versus_case_pending = false
		_versus_pending_case_id = ""
		_versus_waiting = false
		_hide_versus_waiting()
		_status.text = tr("BOARD_VERSUS_NO_CASES")
		APIService.versus_queue_active = false
		return
	if (
		APIService.selected_mode == "versus"
		and case_data.is_empty()
		and (status_code == 0 or status_code >= 500)
	):
		_versus_case_pending = false
		_versus_joining_match_id = ""
		_status.text = tr("BOARD_MATCHMAKING_RETRY")
		_show_versus_waiting("BOARD_WAITING_FOR_MATCH")
		_versus_retry_elapsed = 3.0
		APIService.versus_queue_active = true
		return
	if not _saga_match_id.is_empty():
		_saga_request_in_flight = false
		if status_code == 401:
			_status.text = tr("ERROR_SESSION_EXPIRED")
		else:
			_status.text = tr("BOARD_SAGA_PENDING")
		return
	if _try_load_offline_demo_case(status_code, message):
		if status_code == 401:
			_status.text = tr("ERROR_SESSION_EXPIRED")
		return
	_finish_case_folder_transition()
	if message.strip_edges() == "NOT_IMPLEMENTED":
		return
	_request_started = false
	_status.text = message
	if status_code == 401:
		_status.text = tr("ERROR_SESSION_EXPIRED")


func _try_load_offline_demo_case(status_code: int, message: String) -> bool:
	if SafeText.text(case_data.get("id"), "") != OfflineDemoCase.CASE_ID:
		return false
	if (
		status_code != 0
		and message.strip_edges() != "CONNECTION_ERROR"
		and status_code != 404
		and status_code != 401
	):
		return false
	if _rendered_case_id == OfflineDemoCase.CASE_ID:
		return false
	var demo_case := OfflineDemoCase.load_document()
	if demo_case.is_empty():
		return false
	demo_case["offlineDemo"] = true
	_on_case_loaded(demo_case)
	return true


## M2 stubs keep a neutral state instead of painting an error.
func _on_feature_unavailable(_feature: String) -> void:
	_request_started = false
	if is_instance_valid(_status):
		_status.text = tr("UI_NOT_AVAILABLE")


## Logout: freeze timers and polling, forget the local match and never send
## another request for the previous player. The case stays visible.
func _on_logged_out() -> void:
	APIService.versus_queue_active = false
	_session_ended = true
	_request_started = false
	_versus_waiting = false
	_versus_case_pending = false
	_versus_joining_match_id = ""
	_poll_elapsed = 0.0
	timed_match_id = ""
	APIService.classic_match_id = ""
	classic_attempt_id = ""
	versus_match_id = ""
	_saga_match_id = ""
	_saga_request_in_flight = false
	_pending_saga_result.clear()
	_timed_match_started = false
	_opponent_progress.value = 0.0
	_opponent_progress.visible = false
	_versus_status_label.visible = false
	_hide_versus_waiting()
	if is_instance_valid(_status):
		_status.text = tr("ERROR_SESSION_EXPIRED")


func _show_result(won: bool, result: Dictionary) -> void:
	if _result_dialog_shown:
		return
	APIService.clear_retry_action()
	_set_validation_pending(false)
	_result_open = true
	_result_dialog_shown = true
	_timed_match_started = false
	var winner_id := SafeText.text(result.get("winnerId"), "")
	if not winner_id.is_empty() and not APIService.current_user_id.is_empty():
		won = winner_id == APIService.current_user_id
	AudioManager.play_effect("victory" if won else "game_over")
	var match_id := SafeText.text(result.get("matchId"), "")
	if match_id.is_empty():
		match APIService.selected_mode:
			"classic":
				match_id = APIService.classic_match_id
			"timed":
				match_id = timed_match_id
			"versus":
				match_id = versus_match_id
	LocalPlayerData.record_game(
		{
			"matchId": match_id,
			"caseId": SafeText.text(case_data.get("id"), ""),
			"title": SafeText.text(case_data.get("title"), tr("CASES_UNTITLED")),
			"mode": APIService.selected_mode,
			"result": "WON" if won else "LOST",
			"won": won,
			"timeSeconds": SafeText.integer(result.get("timeSeconds"), elapsed_seconds),
			"timestamp": int(Time.get_unix_time_from_system())
		}
	)
	if APIService.selected_mode == "versus":
		_show_versus_result_dialog(won, result)
		return
	var result_title := tr("BOARD_CASE_CLEARED") if won else tr("BOARD_NOT_SOLVED")
	var outcome_text := (
		"%s\n%s: %d\n%s: %d"
		% [
			tr("BOARD_RESULT_WIN") if won else tr("BOARD_RESULT_LOSS"),
			tr("BOARD_TIME"),
			SafeText.integer(result.get("timeSeconds"), elapsed_seconds),
			tr("BOARD_XP_BONUS"),
			SafeText.integer(result.get("xpDelta"), SafeText.integer(result.get("bonus"), 0))
		]
	)
	if SafeText.text(result.get("sagaStatus"), "") == "CONFIRMED":
		outcome_text += "\n" + tr("BOARD_SAGA_CONFIRMED")
	elif SafeText.text(result.get("sagaStatus"), "") == "CANCELLED":
		outcome_text += "\n" + tr("BOARD_SAGA_CANCELLED")
	var result_actions: Array[Dictionary] = []
	if won:
		result_actions.append(
			{"text": tr("BOARD_RETURN_HOME"), "action": _return_to_main_menu, "primary": true}
		)
	else:
		result_actions.append(
			{"text": tr("BOARD_TIMEOUT_RETRY"), "action": _retry_board, "primary": true}
		)
		result_actions.append(
			{"text": tr("BOARD_RETURN_HOME"), "action": _return_to_main_menu, "primary": false}
		)
	_show_pixel_modal(result_title, outcome_text, result_actions, _return_to_main_menu)
	UIManager.show_toast(
		tr("BOARD_RESULT_WIN") if won else tr("BOARD_RESULT_LOSS"), "success" if won else "error"
	)


func _update_timer() -> void:
	if not is_instance_valid(_timer_label):
		return
	var displayed_seconds := (
		_remaining_seconds() if APIService.selected_mode == "timed" else elapsed_seconds
	)
	_timer_label.text = "%02d:%02d" % [int(displayed_seconds / 60), displayed_seconds % 60]
	if (
		APIService.selected_mode == "timed"
		and _timed_match_started
		and displayed_seconds > 0
		and displayed_seconds <= 10
		and not _countdown_audio_played
	):
		AudioManager.play_effect("countdown")
		_countdown_audio_played = true
	var background := Color("#FAF6EC")
	var border := Color("#2B211B")
	var font_color := INK
	if APIService.selected_mode == "timed" and displayed_seconds <= 10:
		border = Color("#C93B2B")
		font_color = Color("#C93B2B")
	elif APIService.selected_mode == "timed" and displayed_seconds < 30:
		background = Color("#F5D78E")
	var timer_style := PIXEL_UI_STYLE.flat_panel(background, 4.0, border)
	timer_style.set_border_width_all(2)
	timer_style.anti_aliasing = false
	_timer_label.add_theme_stylebox_override("normal", timer_style)
	_timer_label.add_theme_color_override("font_color", font_color)
	if is_instance_valid(_timed_progress) and APIService.selected_mode == "timed":
		var progress := 100.0
		if _timed_total_seconds > 0:
			progress = clampf(float(displayed_seconds) / float(_timed_total_seconds) * 100.0, 0.0, 100.0)
		_timed_progress.value = progress
		var fill_color := Color("#3D6B4F")
		if progress <= 20.0:
			fill_color = Color("#C93B2B")
		elif progress <= 50.0:
			fill_color = Color("#C88B2A")
		_timed_progress.add_theme_stylebox_override(
			"fill", PIXEL_UI_STYLE.flat_panel(fill_color, 0.0, Color("#2B211B"), Vector2.ZERO)
		)
		_timed_progress.modulate.a = (
			0.72 + 0.28 * absf(sin(float(Time.get_ticks_msec()) / 120.0))
			if _timed_match_started and displayed_seconds <= 10
			else 1.0
		)


func _format_versus_result(won: bool, result: Dictionary) -> String:
	var lines: Array[String] = []
	var player1_name := SafeText.text(result.get("player1Name"), tr("BOARD_VERSUS_OPPONENT"))
	var player2_name := SafeText.text(result.get("player2Name"), tr("BOARD_VERSUS_OPPONENT"))
	var winner_id := SafeText.text(result.get("winnerId"), "")
	var player1_id := SafeText.text(result.get("player1"), "")
	var player2_id := SafeText.text(result.get("player2"), "")
	var winner_name := SafeText.text(result.get("winnerName"), "")
	if winner_name.is_empty():
		winner_name = player1_name if winner_id == player1_id else player2_name
	lines.append(tr("BOARD_VERSUS_WINNER") % winner_name)
	if won:
		lines.append(tr("BOARD_RESULT_WIN"))
	else:
		lines.append(tr("BOARD_RESULT_LOSS"))
	var winner_time := SafeText.integer(result.get("timeSeconds"), -1)
	var winner_time_text := (
		_format_clock(winner_time)
		if winner_time >= 0
		else tr("BOARD_TIME_UNAVAILABLE")
	)
	var unfinished_text := tr("BOARD_VERSUS_NOT_FINISHED")
	lines.append("%s: %s" % [player1_name, winner_time_text if winner_id == player1_id else unfinished_text])
	lines.append("%s: %s" % [player2_name, winner_time_text if winner_id != player1_id else unfinished_text])
	var local_player_id := SafeText.text(result.get("userId"), APIService.current_user_id)
	var opponent_name := player1_name
	if local_player_id == player1_id:
		opponent_name = player2_name
	elif local_player_id != player2_id:
		opponent_name = player2_name if (won or winner_id == player1_id) else player1_name
	var opponent_progress := float(_opponent_progress.value)
	var response_progress: Variant = result.get("rival", null)
	if response_progress is int or response_progress is float:
		opponent_progress = clampf(float(response_progress), 0.0, 1.0)
	lines.append(
		tr("BOARD_VERSUS_RIVAL_PROGRESS")
		% [opponent_name, roundi(opponent_progress * 100.0)]
	)
	if result.has("caseId"):
		lines.append("%s: %s" % [tr("BOARD_CASE_FILE"), SafeText.text(case_data.get("title"), tr("BOARD_TITLE"))])
	var solution: Variant = result.get("solution", [])
	if solution is Array and not solution.is_empty():
		lines.append("")
		lines.append(tr("BOARD_VERSUS_SOLUTION"))
		for position: Variant in solution:
			if not position is Dictionary:
				continue
			var character_id := SafeText.text(position.get("characterId"), "")
			var character := _character_by_id(character_id)
			var character_name := SafeText.text(
				character.get("name"), character_id if not character_id.is_empty() else tr("CHARACTER_UNKNOWN")
			)
			var x := SafeText.integer(position.get("x"), 0) - _api_x_offset
			var y := SafeText.integer(position.get("y"), 0) - _api_y_offset
			lines.append("%s: %d, %d" % [character_name, x + 1, y + 1])
	return "\n".join(lines)


func _format_clock(seconds: int) -> String:
	return "%02d:%02d" % [int(seconds / 60), seconds % 60]


func _show_versus_result_dialog(won: bool, result: Dictionary) -> void:
	_clear_pixel_modal()
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_modal_layer = layer
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("#1E1815", 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var viewport_size := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(
		minf(760.0, maxf(340.0, viewport_size.x - 48.0)),
		minf(540.0, maxf(320.0, viewport_size.y - 32.0))
	)
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(16.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	var title_row := HBoxContainer.new()
	content.add_child(title_row)
	var title := _result_label(tr("BOARD_VERSUS_RESULT_TITLE"), 23, INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(title)
	var close_button := _button("×")
	close_button.custom_minimum_size = Vector2(36, 36)
	close_button.tooltip_text = tr("UI_CLOSE")
	close_button.pressed.connect(_on_pixel_modal_action.bind(_return_to_main_menu))
	title_row.add_child(close_button)

	var player1_name := SafeText.text(result.get("player1Name"), tr("BOARD_VERSUS_OPPONENT"))
	var player2_name := SafeText.text(result.get("player2Name"), tr("BOARD_VERSUS_OPPONENT"))
	var player1_id := SafeText.text(result.get("player1"), "")
	var player2_id := SafeText.text(result.get("player2"), "")
	var winner_id := SafeText.text(result.get("winnerId"), "")
	var winner_name := SafeText.text(result.get("winnerName"), "")
	if winner_name.is_empty():
		winner_name = player1_name if winner_id == player1_id else player2_name
	var winner_card := _result_card(
		content,
		Color("#E5EEDC") if won else Color("#F4E7DC"),
		Color("#57754C") if won else Color("#A85243")
	)
	var winner_content := VBoxContainer.new()
	winner_content.add_theme_constant_override("separation", 2)
	winner_card.add_child(winner_content)
	winner_content.add_child(_result_label(tr("BOARD_VERSUS_WINNER_LABEL"), 13, MUTED))
	var winner_name_label := _result_label(winner_name, 22, INK)
	winner_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	winner_content.add_child(winner_name_label)
	winner_content.add_child(
		_result_label(tr("BOARD_RESULT_WIN") if won else tr("BOARD_RESULT_LOSS"), 14, MUTED)
	)

	var players_row := HBoxContainer.new()
	players_row.add_theme_constant_override("separation", 8)
	players_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(players_row)
	var winner_time := SafeText.integer(result.get("timeSeconds"), -1)
	var winner_time_text := _format_clock(winner_time) if winner_time >= 0 else tr("BOARD_TIME_UNAVAILABLE")
	var unfinished_text := tr("BOARD_VERSUS_NOT_FINISHED")
	players_row.add_child(
		_result_player_card(
			player1_name,
			winner_time_text if winner_id == player1_id else unfinished_text,
			winner_id == player1_id
		)
	)
	players_row.add_child(
		_result_player_card(
			player2_name,
			winner_time_text if winner_id == player2_id else unfinished_text,
			winner_id == player2_id
		)
	)

	var case_title := SafeText.text(case_data.get("title"), tr("BOARD_TITLE"))
	var case_card := _result_card(content, Color("#F7F1E3"), Color("#B79A6A"))
	var case_label := _result_label("%s  ·  %s" % [tr("BOARD_CASE_FILE"), case_title], 14, INK)
	case_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	case_card.add_child(case_label)

	var local_player_id := SafeText.text(result.get("userId"), APIService.current_user_id)
	var opponent_name := player1_name
	if local_player_id == player1_id:
		opponent_name = player2_name
	elif local_player_id != player2_id:
		opponent_name = player2_name if (won or winner_id == player1_id) else player1_name
	var opponent_progress := float(_opponent_progress.value)
	var response_progress: Variant = result.get("rival", null)
	if response_progress is int or response_progress is float:
		opponent_progress = clampf(float(response_progress), 0.0, 1.0)
	var progress_box := VBoxContainer.new()
	progress_box.add_theme_constant_override("separation", 4)
	content.add_child(progress_box)
	progress_box.add_child(
		_result_label(
			tr("BOARD_VERSUS_RIVAL_PROGRESS") % [opponent_name, roundi(opponent_progress * 100.0)],
			14,
			INK
		)
	)
	var progress := ProgressBar.new()
	progress.min_value = 0.0
	progress.max_value = 100.0
	progress.value = opponent_progress * 100.0
	progress.show_percentage = false
	progress.custom_minimum_size.y = 16
	progress.add_theme_stylebox_override(
		"background", PIXEL_UI_STYLE.flat_panel(Color("#E1D8C7"), 0.0, Color("#8F806C"), Vector2.ZERO)
	)
	progress.add_theme_stylebox_override(
		"fill", PIXEL_UI_STYLE.flat_panel(PIXEL_UI_STYLE.PRIMARY_BUTTON, 0.0, Color("#2F523D"), Vector2.ZERO)
	)
	progress_box.add_child(progress)

	var solution: Variant = result.get("solution", [])
	if solution is Array and not solution.is_empty():
		var solution_card := _result_card(content, Color("#FBF7EC"), Color("#B79A6A"))
		var solution_content := VBoxContainer.new()
		solution_content.add_theme_constant_override("separation", 6)
		solution_card.add_child(solution_content)
		solution_content.add_child(_result_label(tr("BOARD_VERSUS_SOLUTION"), 16, INK))
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size.y = 112
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		solution_content.add_child(scroll)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		scroll.add_child(grid)
		for position: Variant in solution:
			if not position is Dictionary:
				continue
			var character_id := SafeText.text(position.get("characterId"), "")
			var character := _character_by_id(character_id)
			var character_name := SafeText.text(
				character.get("name"),
				character_id if not character_id.is_empty() else tr("CHARACTER_UNKNOWN")
			)
			var x := SafeText.integer(position.get("x"), 0) - _api_x_offset + 1
			var y := SafeText.integer(position.get("y"), 0) - _api_y_offset + 1
			var item := _result_card(grid, Color("#F3EFE6"), Color("#D0C2A9"))
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var item_row := HBoxContainer.new()
			item_row.add_theme_constant_override("separation", 8)
			item.add_child(item_row)
			var name_label := _result_label(character_name, 14, INK)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item_row.add_child(name_label)
			item_row.add_child(_result_label("%d × %d" % [x, y], 14, MUTED))

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(actions)
	var return_button := _button(tr("BOARD_RETURN_MENU"), true)
	return_button.pressed.connect(_on_pixel_modal_action.bind(_return_to_main_menu))
	actions.add_child(return_button)


func _result_card(parent: Container, background: Color, border: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel", PIXEL_UI_STYLE.flat_panel(background, 8.0, border, Vector2.ZERO)
	)
	parent.add_child(card)
	return card


func _result_player_card(player_name: String, outcome: String, is_winner: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		PIXEL_UI_STYLE.flat_panel(
			Color("#F7F1E3"), 8.0, Color("#94652A") if is_winner else Color("#C8BFA8"), Vector2.ZERO
		)
	)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 3)
	card.add_child(layout)
	var name_label := _result_label(player_name, 16, INK)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(name_label)
	layout.add_child(_result_label(outcome, 13, MUTED))
	return card


func _result_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _show_pixel_modal(
	title_text: String,
	body_text: String,
	buttons: Array[Dictionary],
	close_action: Callable = Callable()
) -> void:
	_clear_pixel_modal()
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_modal_layer = layer
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("#1E1815", 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 220)
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(18.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var title_row := HBoxContainer.new()
	content.add_child(title_row)
	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", INK)
	title_row.add_child(title)
	var close_button := _button("×")
	close_button.custom_minimum_size = Vector2(36, 36)
	close_button.tooltip_text = tr("UI_CLOSE")
	close_button.pressed.connect(_on_pixel_modal_action.bind(close_action))
	title_row.add_child(close_button)
	var body := Label.new()
	body.text = body_text
	body.custom_minimum_size.x = 440
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", INK)
	content.add_child(body)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	for button_spec in buttons:
		var button := _button(SafeText.text(button_spec.get("text"), tr("UI_BACK")), bool(button_spec.get("primary", false)))
		var action: Callable = button_spec.get("action", Callable())
		button.pressed.connect(_on_pixel_modal_action.bind(action))
		actions.add_child(button)


func _on_pixel_modal_action(action: Callable) -> void:
	_clear_pixel_modal()
	if action.is_valid():
		action.call()


func _clear_pixel_modal() -> void:
	if is_instance_valid(_modal_layer):
		_modal_layer.queue_free()
	_modal_layer = null


func _lock_board_interaction() -> void:
	get_viewport().gui_cancel_drag()
	for cell in cells:
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for control in find_children("*", "BaseButton", true, false):
		(control as BaseButton).disabled = true


func _retry_board() -> void:
	var error := get_tree().reload_current_scene()
	if error != OK:
		push_error("Could not reload the game board: %s" % error_string(error))


func _return_to_main_menu() -> void:
	_change_scene("res://scenes/main_menu/main_menu.tscn")


func _timed_duration_for_case(dto: Dictionary) -> int:
	var difficulty := SafeText.text(dto.get("difficulty"), "").strip_edges().to_upper()
	return int(TIMED_SECONDS_BY_DIFFICULTY.get(difficulty, 300))


func _remaining_seconds() -> int:
	if _timed_deadline_unix > 0:
		var estimated_server_time := Time.get_unix_time_from_system() + _server_clock_offset
		return maxi(0, _timed_deadline_unix - int(estimated_server_time))
	return maxi(0, time_limit_seconds - elapsed_seconds)


func _animate_cell(cell: Control, color: Color) -> void:
	var tween := create_tween()
	tween.tween_property(cell, "modulate", color, 0.12)
	tween.tween_property(cell, "modulate", Color.WHITE, 0.32)


func _coordinate_key(x: int, y: int) -> String:
	return "%d:%d" % [x, y]


func _positions_for_api() -> Array[Dictionary]:
	var api_positions: Array[Dictionary] = []
	for position: Dictionary in positions:
		api_positions.append(
			{
				"characterId": str(position["characterId"]),
				"x": int(position["x"]) + _api_x_offset,
				"y": int(position["y"]) + _api_y_offset
			}
		)
	return api_positions


func _solution_payload() -> Dictionary:
	return {"positions": _positions_for_api()}


func _leave_board() -> void:
	var active_match := (
		_timed_match_started
		or not classic_attempt_id.is_empty()
		or not versus_match_id.is_empty()
	)
	if active_match and not _result_open:
		_show_leave_confirmation()
		return
	_confirm_leave_board()


func _show_leave_confirmation() -> void:
	if is_instance_valid(_leave_confirmation_overlay):
		return
	var overlay := Control.new()
	overlay.name = "LeaveMatchConfirmation"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 1000
	overlay.theme = PIXEL_UI_STYLE.ui_theme()
	_leave_confirmation_overlay = overlay
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(PIXEL_UI_STYLE.INK, 0.58)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 220)
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(18.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var title := Label.new()
	title.text = tr("BOARD_CONFIRM_LEAVE_TITLE")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", PIXEL_UI_STYLE.INK)
	content.add_child(title)
	var message := Label.new()
	message.text = tr("BOARD_CONFIRM_LEAVE")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.y = 62
	message.add_theme_color_override("font_color", PIXEL_UI_STYLE.INK)
	content.add_child(message)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	var cancel_button := _button(tr("UI_CANCEL"))
	cancel_button.pressed.connect(overlay.queue_free)
	actions.add_child(cancel_button)
	var leave_button := _button(tr("BOARD_CONFIRM_LEAVE_ACTION"), true)
	leave_button.pressed.connect(
		func() -> void:
			overlay.queue_free()
			_confirm_leave_board()
	)
	actions.add_child(leave_button)
	cancel_button.grab_focus()


func _confirm_leave_board() -> void:
	_timed_match_started = false
	get_viewport().gui_cancel_drag()
	_change_scene("res://scenes/cases/CaseLibrary.tscn")


func _change_scene(scene_path: String) -> void:
	var error := get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("Could not open scene %s: %s" % [scene_path, error_string(error)])


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(10.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return panel


func _folder_style(
	background: Color,
	content_margin: float = 8.0,
	border_width: int = 2,
	shadow_offset: Vector2 = Vector2(3, 3)
) -> StyleBoxFlat:
	var style := PIXEL_UI_STYLE.flat_panel(background, content_margin)
	style.border_color = Color("#2B211B")
	style.set_border_width_all(border_width)
	style.shadow_offset = shadow_offset
	style.shadow_size = 1 if shadow_offset != Vector2.ZERO else 0
	style.shadow_color = Color("#2B211B", 0.42)
	style.anti_aliasing = false
	return style


func _folder_tag(text: String, background: Color, border_width: int = 2) -> Label:
	var tag := Label.new()
	tag.text = text
	tag.custom_minimum_size = Vector2(0, 27)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", INK)
	tag.add_theme_stylebox_override(
		"normal", _folder_style(background, 7.0, border_width, Vector2(3, 3))
	)
	return tag


func _tool_button(
	icon_kind: String, tooltip: String, toggle: bool, callback: Callable
) -> Button:
	var button := Button.new()
	button.name = "%sToolButton" % icon_kind
	button.tooltip_text = tooltip
	button.toggle_mode = toggle
	button.custom_minimum_size = Vector2(36, 36)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon = _tool_icon(icon_kind)
	button.expand_icon = false
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_stylebox_override("normal", _tool_style(false))
	button.add_theme_stylebox_override("hover", _tool_style(false, true))
	button.add_theme_stylebox_override("pressed", _tool_style(true))
	button.add_theme_stylebox_override("hover_pressed", _tool_style(true, true))
	button.add_theme_stylebox_override("focus", _tool_style(false))
	button.add_theme_stylebox_override("disabled", _tool_style(false))
	button.toggled.connect(callback)
	UIManager.bind_hover(button)
	return button


func _tool_style(pressed: bool, hovered: bool = false) -> StyleBoxFlat:
	var background := Color("#E8B858") if pressed else Color("#F7F1E3")
	if hovered and not pressed:
		background = Color("#EFE2C4")
	var style := PIXEL_UI_STYLE.flat_panel(background, 0.0, Color("#1E1815"), Vector2(3, 3))
	style.set_border_width_all(3 if pressed else 2)
	style.content_margin_top = 5.0 if pressed else 4.0
	style.content_margin_bottom = 4.0
	style.shadow_size = 1
	style.shadow_color = Color("#2B211B", 0.42)
	return style


func _tool_icon(kind: String) -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var outline := Color("#2B211B")
	match kind:
		"draft":
			for step in range(8):
				var x := 3 + step
				var y := 10 - step
				_paint_icon_rect(image, x - 1, y - 1, 4, 4, outline)
				_paint_icon_rect(image, x, y, 2, 2, Color("#E8B858"))
			_paint_icon_rect(image, 2, 12, 4, 2, outline)
			_paint_icon_rect(image, 3, 12, 2, 1, Color("#FFFDF7"))
		"eraser":
			for step in range(6):
				var x := 4 + step
				var y := 3 + step
				_paint_icon_rect(image, x - 1, y - 1, 4, 4, outline)
				_paint_icon_rect(image, x, y, 2, 2, Color("#E58A79"))
			_paint_icon_rect(image, 4, 10, 8, 2, outline)
			_paint_icon_rect(image, 5, 10, 6, 1, Color("#FFFDF7"))
		"x", "x_plus":
			for step in range(8):
				for thickness in range(-1, 2):
					_set_icon_pixel(image, 4 + step, 4 + step + thickness, outline)
					_set_icon_pixel(image, 11 - step, 4 + step + thickness, outline)
				if step > 0 and step < 7:
					_set_icon_pixel(image, 4 + step, 4 + step, Color("#D93829"))
					_set_icon_pixel(image, 11 - step, 4 + step, Color("#D93829"))
			if kind == "x_plus":
				_paint_icon_rect(image, 11, 1, 4, 2, outline)
				_paint_icon_rect(image, 12, 0, 2, 4, outline)
				_paint_icon_rect(image, 12, 1, 2, 2, Color("#E8B858"))
	var texture := ImageTexture.create_from_image(image)
	return texture


func _paint_icon_rect(
	image: Image, x: int, y: int, width: int, height: int, color: Color
) -> void:
	for pixel_y in range(y, y + height):
		for pixel_x in range(x, x + width):
			_set_icon_pixel(image, pixel_x, pixel_y, color)


func _set_icon_pixel(image: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and x < image.get_width() and y >= 0 and y < image.get_height():
		image.set_pixel(x, y, color)


func _update_folder_case_details(dto: Dictionary) -> void:
	if not is_instance_valid(_folder_case_title) or not is_instance_valid(_folder_case_metadata):
		return
	_folder_case_title.text = SafeText.text(
		dto.get("title"), SafeText.text(dto.get("name"), tr("BOARD_TITLE"))
	)
	var difficulty := SafeText.text(dto.get("difficulty"), "").to_upper()
	match difficulty:
		"EASY", "FACIL", "FÁCIL":
			difficulty = tr("CASES_EASY")
		"MEDIUM", "MEDIO", "MEDIA":
			difficulty = tr("CASES_MEDIUM")
		"HARD", "DIFICIL", "DIFÍCIL":
			difficulty = tr("CASES_HARD")
		_:
			difficulty = tr("CASES_DIFFICULTY_UNKNOWN") if not difficulty.is_empty() else ""
	var rows := SafeText.integer(dto.get("rows"), 0)
	var columns := SafeText.integer(dto.get("columns"), 0)
	var dimensions := "%d×%d" % [columns, rows] if rows > 0 and columns > 0 else ""
	var details: Array[String] = []
	if not difficulty.is_empty():
		details.append("%s: %s" % [tr("CASES_DIFFICULTY"), difficulty])
	if not dimensions.is_empty():
		details.append(dimensions)
	_folder_case_metadata.text = " · ".join(details)


func _section_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", INK)
	return label


func _section_header(text: String, icon_kind: String) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	var icon := PIXEL_ICON_SCRIPT.new() as DeathDokuPixelArtIcon
	icon.kind = icon_kind
	header.add_child(icon)
	var label := _section_title(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	return header


func _button(text: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	_style_button(button, primary)
	return button


func _style_button(button: Button, primary: bool = false) -> void:
	var horizontal_padding := 24.0
	var button_width := minf(
		140.0, maxf(92.0, button.text.length() * 6.5 + horizontal_padding)
	)
	button.custom_minimum_size = Vector2(button_width, 34)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.add_theme_font_size_override("font_size", 13 if not primary else 14)
	PIXEL_UI_STYLE.style_button(button, primary)
	button.pivot_offset = Vector2(button_width / 2.0, 17)
	UIManager.bind_hover(button)
