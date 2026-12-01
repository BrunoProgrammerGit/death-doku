extends Control

const MUTED := Color("#6E6259")
const INK := Color("#1E1815")
const SafeText := preload("res://core/SafeText.gd")
const OfflineDemoCase := preload("res://data/OfflineDemoCase.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const CASE_CATEGORIES := [
	"", "HOGAR", "OFICINAS", "TRABAJO", "TURISTICO", "EXTERIORES", "MUSEO",
	"MISTERIO", "HOTEL", "TRANSPORTE", "TURISMO", "MANSION", "OCIO", "CIENCIA",
	"CULTURA", "CAMPO", "HISTORIA", "ESPIONAJE", "NÁUTICA", "AVENTURA", "CRIMEN",
	"CINE", "ESPACIO"
]
const CASE_CATEGORY_KEYS := [
	"CASES_ALL_CATEGORIES", "CASES_HOME", "CASES_OFFICES", "CASES_WORK", "CASES_TOURIST",
	"CASES_CAT_EXTERIORES", "CASES_CAT_MUSEO", "CASES_CAT_MISTERIO", "CASES_CAT_HOTEL",
	"CASES_CAT_TRANSPORTE", "CASES_CAT_TURISMO", "CASES_CAT_MANSION", "CASES_CAT_OCIO",
	"CASES_CAT_CIENCIA", "CASES_CAT_CULTURA", "CASES_CAT_CAMPO", "CASES_CAT_HISTORIA",
	"CASES_CAT_ESPIONAJE", "CASES_CAT_NAUTICA", "CASES_CAT_AVENTURA", "CASES_CAT_CRIMEN",
	"CASES_CAT_CINE", "CASES_CAT_ESPACIO"
]
const DIFFICULTY_STYLES := {
	"EASY": {"label": "CASES_EASY", "color": Color("#55B879")},
	"FACIL": {"label": "CASES_EASY", "color": Color("#55B879")},
	"MEDIUM": {"label": "CASES_MEDIUM", "color": Color("#E6B84A")},
	"MEDIO": {"label": "CASES_MEDIUM", "color": Color("#E6B84A")},
	"HARD": {"label": "CASES_HARD", "color": Color("#E74C3C")},
	"DIFICIL": {"label": "CASES_HARD", "color": Color("#E74C3C")},
	"EXPERT": {"label": "CASES_EXPERT", "color": Color("#9B59B6")}
}

var _category_filter: OptionButton
var _difficulty_filter: OptionButton
var _case_list: GridContainer
var _case_scroll: ScrollContainer
var _status: Label
var _auth_modal: Window
var _sign_in_button: Button
var _admin_button: Button
var _admin_window: Window
var _admin_editor: TextEdit
var _admin_status: Label
var _admin_publish_button: Button
var _admin_file_dialog: FileDialog
var _admin_manage_window: Window
var _admin_manage_list: VBoxContainer
var _admin_manage_status: Label
var _admin_delete_confirmation: ConfirmationDialog
var _pending_versus_login := false
var _cases_loading := false
var _case_summaries: Array = []
var _mode_buttons: Dictionary = {}


func _ready() -> void:
	AudioManager.play_music("background")
	PIXEL_UI_STYLE.apply_theme(self)
	_build_interface()
	get_viewport().size_changed.connect(_update_case_grid_columns)
	call_deferred("_update_case_grid_columns")
	APIService.case_library_loaded.connect(_on_cases_loaded)
	APIService.auth_logged_out.connect(_on_logged_out)
	APIService.api_error.connect(_on_api_error)
	APIService.offline_mode_changed.connect(_on_offline_mode_changed)
	APIService.feature_unavailable.connect(_on_feature_unavailable)
	APIService.profile_stats_loaded.connect(_on_profile_stats_loaded)
	APIService.auth_login_succeeded.connect(_on_login_succeeded)
	APIService.auth_registered.connect(_on_login_profile_completed)
	APIService.admin_case_create_finished.connect(_on_admin_case_create_finished)
	APIService.admin_cases_loaded.connect(_on_admin_cases_loaded)
	APIService.admin_cases_load_failed.connect(_on_admin_cases_load_failed)
	APIService.admin_case_delete_finished.connect(_on_admin_case_delete_finished)
	_update_auth_controls()
	if APIService.selected_mode not in ["classic", "timed", "versus"]:
		APIService.selected_mode = "classic"
	if APIService.selected_mode == "versus":
		if APIService.offline_mode:
			APIService.selected_mode = "classic"
			UIManager.show_toast(tr("OFFLINE_VERSUS_UNAVAILABLE"), "info")
	_update_mode_buttons()
	if APIService.selected_mode == "versus":
		APIService.selected_case = {}
		if APIService.has_session():
			call_deferred("_set_mode", "versus")
			return
		_pending_versus_login = true
		_status.text = tr("CASES_VERSUS_LOGIN_REQUIRED")
		call_deferred("_prompt_versus_login")
		return
	if not APIService.has_session():
		_status.text = tr("CASES_LOGIN_REQUIRED")
		return
	_status.text = tr("CASES_LOADING")
	_cases_loading = true
	APIService.load_user_stats()
	APIService.load_case_library()


func _exit_tree() -> void:
	if APIService.case_library_loaded.is_connected(_on_cases_loaded):
		APIService.case_library_loaded.disconnect(_on_cases_loaded)
	if APIService.auth_logged_out.is_connected(_on_logged_out):
		APIService.auth_logged_out.disconnect(_on_logged_out)
	if APIService.api_error.is_connected(_on_api_error):
		APIService.api_error.disconnect(_on_api_error)
	if APIService.offline_mode_changed.is_connected(_on_offline_mode_changed):
		APIService.offline_mode_changed.disconnect(_on_offline_mode_changed)
	if APIService.feature_unavailable.is_connected(_on_feature_unavailable):
		APIService.feature_unavailable.disconnect(_on_feature_unavailable)
	if APIService.profile_stats_loaded.is_connected(_on_profile_stats_loaded):
		APIService.profile_stats_loaded.disconnect(_on_profile_stats_loaded)
	if APIService.auth_login_succeeded.is_connected(_on_login_succeeded):
		APIService.auth_login_succeeded.disconnect(_on_login_succeeded)
	if APIService.auth_registered.is_connected(_on_login_profile_completed):
		APIService.auth_registered.disconnect(_on_login_profile_completed)
	if APIService.admin_case_create_finished.is_connected(_on_admin_case_create_finished):
		APIService.admin_case_create_finished.disconnect(_on_admin_case_create_finished)
	if APIService.admin_cases_loaded.is_connected(_on_admin_cases_loaded):
		APIService.admin_cases_loaded.disconnect(_on_admin_cases_loaded)
	if APIService.admin_cases_load_failed.is_connected(_on_admin_cases_load_failed):
		APIService.admin_cases_load_failed.disconnect(_on_admin_cases_load_failed)
	if APIService.admin_case_delete_finished.is_connected(_on_admin_case_delete_finished):
		APIService.admin_case_delete_finished.disconnect(_on_admin_case_delete_finished)
	if APIService.auth_logged_out.is_connected(_on_logged_out):
		APIService.auth_logged_out.disconnect(_on_logged_out)


func _build_interface() -> void:
	PIXEL_UI_STYLE.add_background(self, 0.42)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(10.0))
	header_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layout.add_child(header_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header_panel.add_child(header)
	var title := Label.new()
	title.text = tr("CASES_TITLE")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var tutorial_button := _button(tr("UI_TUTORIAL"))
	tutorial_button.pressed.connect(_open_tutorial_case)
	header.add_child(tutorial_button)
	_sign_in_button = _button(tr("PROFILE_SIGN_IN"))
	_sign_in_button.pressed.connect(_open_auth)
	_sign_in_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	header.add_child(_sign_in_button)
	_admin_button = _button(tr("ADMIN_CASES_BUTTON"))
	_admin_button.pressed.connect(_open_case_admin)
	_admin_button.visible = false
	header.add_child(_admin_button)
	var profile_button := _button(tr("UI_PROFILE"))
	profile_button.pressed.connect(_open_profile)
	profile_button.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	header.add_child(profile_button)
	var back := _button(tr("UI_BACK"))
	back.pressed.connect(_return_to_main_menu)
	back.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	header.add_child(back)

	var filter_scroll := ScrollContainer.new()
	filter_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(filter_scroll)
	var filters := HBoxContainer.new()
	filters.custom_minimum_size.x = 630
	filters.add_theme_constant_override("separation", 10)
	var filter_panel := PanelContainer.new()
	filter_panel.custom_minimum_size.y = 48
	filter_panel.add_theme_stylebox_override(
		"panel", PIXEL_UI_STYLE.flat_panel(Color("#F3EFE6"), 8.0, Color("#94652A"), Vector2(2, 2))
	)
	filter_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	filter_scroll.add_child(filter_panel)
	filter_panel.add_child(filters)
	var category_label := _label(tr("CASES_CATEGORY"))
	category_label.add_theme_color_override("font_color", INK)
	category_label.add_theme_font_size_override("font_size", 14)
	filters.add_child(category_label)
	_category_filter = OptionButton.new()
	_category_filter.custom_minimum_size.y = 34
	for index in CASE_CATEGORY_KEYS.size():
		_category_filter.add_item(tr(CASE_CATEGORY_KEYS[index]), index)
	_category_filter.item_selected.connect(_load_filtered_cases)
	_category_filter.item_selected.connect(func(_index: int): AudioManager.play_effect("ui_toggle"))
	filters.add_child(_category_filter)
	var difficulty_label := _label(tr("CASES_DIFFICULTY"))
	difficulty_label.add_theme_color_override("font_color", INK)
	difficulty_label.add_theme_font_size_override("font_size", 14)
	filters.add_child(difficulty_label)
	_difficulty_filter = OptionButton.new()
	_difficulty_filter.custom_minimum_size.y = 34
	_difficulty_filter.add_item(tr("CASES_ANY_DIFFICULTY"), 0)
	_difficulty_filter.add_item(tr("CASES_EASY"), 1)
	_difficulty_filter.add_item(tr("CASES_MEDIUM"), 2)
	_difficulty_filter.add_item(tr("CASES_HARD"), 3)
	_difficulty_filter.add_item(tr("CASES_EXPERT"), 4)
	_difficulty_filter.item_selected.connect(_load_filtered_cases)
	_difficulty_filter.item_selected.connect(func(_index: int): AudioManager.play_effect("ui_toggle"))
	filters.add_child(_difficulty_filter)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	var modes_panel := PanelContainer.new()
	modes_panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(6.0))
	modes_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layout.add_child(modes_panel)
	modes_panel.add_child(modes)
	var mode_group := ButtonGroup.new()
	var classic := _button(tr("CASES_CLASSIC"))
	classic.toggle_mode = true
	classic.button_group = mode_group
	PIXEL_UI_STYLE.style_button(classic)
	classic.pressed.connect(_set_mode.bind("classic"))
	classic.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	modes.add_child(classic)
	_mode_buttons["classic"] = classic
	var timed := _button(tr("CASES_TIMED"))
	timed.toggle_mode = true
	timed.button_group = mode_group
	PIXEL_UI_STYLE.style_button(timed)
	timed.pressed.connect(_set_mode.bind("timed"))
	timed.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	modes.add_child(timed)
	_mode_buttons["timed"] = timed
	var versus := _button(tr("CASES_VERSUS"))
	versus.toggle_mode = true
	versus.button_group = mode_group
	PIXEL_UI_STYLE.style_button(versus)
	versus.pressed.connect(AudioManager.play_effect.bind("ui_click"))
	versus.pressed.connect(_set_mode.bind("versus"))
	modes.add_child(versus)
	_mode_buttons["versus"] = versus

	_case_scroll = ScrollContainer.new()
	_case_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_case_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_case_scroll)
	_case_list = GridContainer.new()
	_case_list.name = "CaseCards"
	_case_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_case_list.add_theme_constant_override("h_separation", 14)
	_case_list.add_theme_constant_override("v_separation", 14)
	_case_scroll.add_child(_case_list)
	var status_panel := PanelContainer.new()
	status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_panel.add_theme_stylebox_override(
		"panel", PIXEL_UI_STYLE.flat_panel(Color("#F3EFE6"), 6.0, Color("#94652A"), Vector2(2, 2))
	)
	status_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layout.add_child(status_panel)
	_status = _label(tr("CASES_LOADING"))
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.custom_minimum_size.y = 22
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", INK)
	status_panel.add_child(_status)
	_auth_modal = load("res://scenes/user/AuthModal.tscn").instantiate() as Window
	add_child(_auth_modal)


func _load_filtered_cases(_selected_index: int = 0) -> void:
	var category_index := _category_filter.get_selected_id()
	var difficulty_index := _difficulty_filter.get_selected_id()
	var difficulty_values := ["", "EASY", "MEDIUM", "HARD", "EXPERT"]
	_cases_loading = true
	_status.text = tr("CASES_LOADING")
	APIService.load_case_library(
		CASE_CATEGORIES[category_index], difficulty_values[difficulty_index]
	)


func _on_cases_loaded(case_summaries: Array) -> void:
	_cases_loading = false
	_case_summaries = case_summaries.duplicate(true)
	_render_case_summaries()


func _on_profile_stats_loaded(_stats: Dictionary) -> void:
	if not _cases_loading and not _case_summaries.is_empty():
		_render_case_summaries()


func _render_case_summaries() -> void:
	for child in _case_list.get_children():
		child.queue_free()
	var summaries_to_render: Array = []
	for summary: Variant in _case_summaries:
		if (
			summary is Dictionary
			and SafeText.text(summary.get("id"), "") != OfflineDemoCase.CASE_ID
			and not bool(summary.get("offlineDemo", false))
		):
			summaries_to_render.append(summary.duplicate(true))
	if summaries_to_render.is_empty():
		_status.text = tr("CASES_EMPTY")
		return
	_status.text = "%d %s" % [summaries_to_render.size(), tr("CASES_COUNT")]
	for index in summaries_to_render.size():
		var summary: Variant = summaries_to_render[index]
		if not summary is Dictionary:
			continue
		var card := _case_row(summary)
		card.modulate.a = 0.0
		card.scale = Vector2(0.97, 0.97)
		_case_list.add_child(card)
		call_deferred("_animate_case_card", card, index)


func _update_case_grid_columns() -> void:
	if not is_instance_valid(_case_list):
		return
	var available_width := _case_scroll.size.x
	if available_width <= 0.0:
		available_width = get_viewport_rect().size.x - 56.0
	_case_list.columns = 3 if available_width >= 1120.0 else (2 if available_width >= 720.0 else 1)


func _animate_case_card(card: Control, index: int) -> void:
	await get_tree().process_frame
	if not is_instance_valid(card) or card.is_queued_for_deletion():
		return
	card.pivot_offset = card.size / 2.0
	var delay := minf(index * 0.045, 0.6)
	var tween := card.create_tween()
	tween.set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, 0.24).set_delay(delay)
	tween.tween_property(card, "scale", Vector2.ONE, 0.3).set_delay(delay).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)


func _set_case_card_hover(card: Control, hovered: bool) -> void:
	if is_instance_valid(card):
		card.modulate = Color("#FFF8E8") if hovered else Color.WHITE


func _case_row(summary: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "CaseCard"
	panel.custom_minimum_size = Vector2(280, 228)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.wood_frame(8.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_entered.connect(_set_case_card_hover.bind(panel, true))
	panel.mouse_exited.connect(_set_case_card_hover.bind(panel, false))
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(10.0))
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(paper)
	var item := VBoxContainer.new()
	item.add_theme_constant_override("separation", 8)
	paper.add_child(item)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	item.add_child(heading)
	var folder_icon := DeathDokuPixelArtIcon.new()
	folder_icon.kind = "folder"
	heading.add_child(folder_icon)
	var category := _label(_category_label(SafeText.text(summary.get("category"), "")))
	category.add_theme_font_size_override("font_size", 12)
	category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(category)
	var title := _label(SafeText.text(summary.get("title"), tr("CASES_UNTITLED")))
	title.name = "CaseTitle"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.y = 48
	item.add_child(title)
	var separator := HSeparator.new()
	separator.add_theme_color_override("separator_color", Color("#A58A60"))
	item.add_child(separator)
	var metadata_text := "%d × %d" % [
		SafeText.integer(summary.get("rows"), 0),
		SafeText.integer(summary.get("columns"), 0)
	]
	if bool(summary.get("offlineDemo", false)):
		metadata_text += "   ·   " + tr("CASES_LOCAL_DEMO")
	var metadata := _label(metadata_text)
	metadata.add_theme_font_size_override("font_size", 12)
	metadata.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metadata.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.add_child(metadata)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item.add_child(spacer)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	item.add_child(footer)
	footer.add_child(_difficulty_badge(SafeText.text(summary.get("difficulty"), "")))
	var open_button := _button(tr("CASES_OPEN"))
	open_button.name = "OpenCase"
	var required_level := SafeText.integer(summary.get("requiredLevel"), 1)
	var locked := required_level > APIService.account_level
	if locked:
		open_button.text = tr("CASES_LOCKED")
		open_button.disabled = true
		open_button.tooltip_text = "%s: %d" % [tr("CASES_LEVEL_REQUIRED"), required_level]
	else:
		open_button.pressed.connect(_open_case.bind(summary))
	open_button.custom_minimum_size.x = maxf(open_button.custom_minimum_size.x, 116.0)
	footer.add_child(open_button)
	return panel


func _difficulty_badge(raw_difficulty: String) -> Control:
	var normalized := raw_difficulty.strip_edges().to_upper()
	var definition: Dictionary = DIFFICULTY_STYLES.get(
		normalized, {"label": "CASES_DIFFICULTY_UNKNOWN", "color": Color("#85858F")}
	)
	var accent: Color = definition["color"]
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := PIXEL_UI_STYLE.flat_panel(accent.lightened(0.65), 4.0)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	badge.add_theme_stylebox_override("panel", style)
	var label := _label(tr(str(definition["label"])))
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", INK)
	badge.add_child(label)
	return badge


func _open_case(summary: Dictionary) -> void:
	AudioManager.play_effect("case_start")
	# Practice is reserved for the local tutorial; opening a catalog case must start a match.
	if APIService.selected_mode != "classic" and APIService.selected_mode != "timed" and APIService.selected_mode != "versus":
		APIService.selected_mode = "classic"
	APIService.selected_case = summary
	_change_scene("res://scenes/board/GameBoard.tscn")


func _open_profile() -> void:
	_change_scene("res://scenes/user/UserProfile.tscn")


func _return_to_main_menu() -> void:
	_change_scene("res://scenes/main_menu/main_menu.tscn")


func _change_scene(scene_path: String) -> void:
	var error := get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("Could not open scene %s: %s" % [scene_path, error_string(error)])


func _open_tutorial_case() -> void:
	var demo_case := OfflineDemoCase.load_document()
	if demo_case.is_empty():
		_status.text = tr("CASES_ERROR_GENERIC")
		return
	AudioManager.play_effect("case_start")
	demo_case["offlineDemo"] = true
	demo_case["localTutorial"] = true
	APIService.selected_mode = "practice"
	APIService.selected_case = demo_case
	var change_error := get_tree().change_scene_to_file("res://scenes/board/GameBoard.tscn")
	if change_error != OK:
		_status.text = tr("CASES_ERROR_GENERIC")


func _set_mode(mode: String) -> void:
	if APIService.offline_mode and mode == "versus":
		_update_mode_buttons()
		UIManager.show_toast(tr("OFFLINE_VERSUS_UNAVAILABLE"), "info")
		return
	if mode == "versus":
		APIService.selected_mode = "versus"
		_update_mode_buttons()
		APIService.selected_case = {}
		if not APIService.has_session():
			_pending_versus_login = true
			_status.text = tr("CASES_VERSUS_LOGIN_REQUIRED")
			_open_auth()
			return
		_change_scene("res://scenes/board/GameBoard.tscn")
		return
	APIService.selected_mode = mode
	_update_mode_buttons()
	var labels := {
		"classic": tr("CASES_MODE_CLASSIC"),
		"timed": tr("CASES_MODE_TIMED"),
		"versus": tr("CASES_MODE_VERSUS")
	}
	_status.text = "%s: %s" % [tr("CASES_MODE_SELECTED"), labels[mode]]


func _update_mode_buttons() -> void:
	for mode in _mode_buttons:
		var button := _mode_buttons[mode] as Button
		button.button_pressed = mode == APIService.selected_mode


func _open_auth() -> void:
	if APIService.has_session():
		_update_auth_controls()
		return
	_auth_modal.call("open_modal")


func _prompt_versus_login() -> void:
	if APIService.has_session():
		_set_mode("versus")
		return
	_status.text = tr("CASES_VERSUS_LOGIN_REQUIRED")
	_open_auth()


func _on_login_succeeded(user: Dictionary) -> void:
	_update_auth_controls()
	if (
		_pending_versus_login
		and APIService.selected_mode == "versus"
		and not SafeText.text(user.get("name"), "").strip_edges().is_empty()
		and not SafeText.text(user.get("avatar"), "").strip_edges().is_empty()
	):
		_resume_pending_versus()
		return
	_load_cases_after_auth()


func _on_login_profile_completed(_user: Dictionary) -> void:
	_update_auth_controls()
	if _pending_versus_login:
		_resume_pending_versus()
	else:
		_load_cases_after_auth()


func _load_cases_after_auth() -> void:
	if _cases_loading or not _case_summaries.is_empty() or not APIService.has_session():
		return
	APIService.load_user_stats()
	_load_filtered_cases()

func _resume_pending_versus() -> void:
	if not _pending_versus_login or not APIService.has_session():
		return
	_pending_versus_login = false
	_set_mode("versus")


func _update_auth_controls() -> void:
	if is_instance_valid(_sign_in_button):
		_sign_in_button.visible = not APIService.has_session()
	if is_instance_valid(_admin_button):
		_admin_button.visible = APIService.has_role("ADMIN")
	if is_instance_valid(_admin_window) and not APIService.has_role("ADMIN"):
		_admin_window.hide()


func _open_admin_manage_window() -> void:
	if not APIService.has_role("ADMIN"):
		return
	if not is_instance_valid(_admin_manage_window):
		_admin_manage_window = Window.new()
		_admin_manage_window.title = tr("ADMIN_MANAGE_TITLE")
		_admin_manage_window.size = Vector2i(680, 560)
		_admin_manage_window.min_size = Vector2i(520, 400)
		_admin_manage_window.close_requested.connect(_admin_manage_window.hide)
		_admin_manage_window.theme = PIXEL_UI_STYLE.ui_theme()
		add_child(_admin_manage_window)
		var paper_background := PanelContainer.new()
		paper_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		paper_background.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(0.0))
		paper_background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		paper_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_admin_manage_window.add_child(paper_background)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 16)
		margin.add_theme_constant_override("margin_right", 16)
		margin.add_theme_constant_override("margin_top", 14)
		margin.add_theme_constant_override("margin_bottom", 14)
		_admin_manage_window.add_child(margin)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 8)
		margin.add_child(column)
		var heading := _label(tr("ADMIN_MANAGE_TITLE"))
		heading.add_theme_font_size_override("font_size", 22)
		heading.add_theme_color_override("font_color", INK)
		column.add_child(heading)
		_admin_manage_status = _label(tr("ADMIN_LOADING_CASES"))
		_admin_manage_status.add_theme_color_override("font_color", INK)
		_admin_manage_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_admin_manage_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_admin_manage_status.custom_minimum_size.x = 0
		column.add_child(_admin_manage_status)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.x = 0
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		_admin_manage_list = VBoxContainer.new()
		_admin_manage_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_admin_manage_list.custom_minimum_size.x = 0
		_admin_manage_list.add_theme_constant_override("separation", 8)
		scroll.add_child(_admin_manage_list)
		var footer := HBoxContainer.new()
		footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.alignment = BoxContainer.ALIGNMENT_END
		footer.add_theme_constant_override("separation", 10)
		column.add_child(footer)
		var reload := _button(tr("ADMIN_RELOAD_CASES"))
		reload.pressed.connect(APIService.load_admin_cases)
		footer.add_child(reload)
		var close := _button(tr("UI_CLOSE"))
		close.pressed.connect(_admin_manage_window.hide)
		footer.add_child(close)
		_admin_delete_confirmation = ConfirmationDialog.new()
		_admin_delete_confirmation.title = tr("ADMIN_DELETE_TITLE")
		_admin_delete_confirmation.confirmed.connect(_confirm_admin_case_delete)
		_admin_manage_window.add_child(_admin_delete_confirmation)
	_admin_manage_window.popup_centered(Vector2i(680, 560))
	_admin_manage_status.text = tr("ADMIN_LOADING_CASES")
	APIService.load_admin_cases()


func _on_admin_cases_loaded(cases: Array) -> void:
	if not is_instance_valid(_admin_manage_list):
		return
	for child in _admin_manage_list.get_children():
		child.queue_free()
	if cases.is_empty():
		_admin_manage_status.text = tr("ADMIN_NO_CASES")
		return
	_admin_manage_status.text = tr("ADMIN_DELETE_HELP")
	for item: Variant in cases:
		if not item is Dictionary:
			continue
		var case_id := SafeText.text(item.get("id"), "")
		if case_id.is_empty():
			continue
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size.x = 0
		row.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.flat_panel(PIXEL_UI_STYLE.PAPER_BUTTON, 8.0, PIXEL_UI_STYLE.ACCENT, Vector2.ZERO))
		_admin_manage_list.add_child(row)
		var row_content := VBoxContainer.new()
		row_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_content.custom_minimum_size.x = 0
		row_content.add_theme_constant_override("separation", 6)
		row.add_child(row_content)
		var title := _label("%s · %s" % [SafeText.text(item.get("title"), case_id), SafeText.text(item.get("category"), "")])
		title.add_theme_color_override("font_color", INK)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size.x = 0
		row_content.add_child(title)
		var action_row := HBoxContainer.new()
		action_row.alignment = BoxContainer.ALIGNMENT_END
		row_content.add_child(action_row)
		var delete_button := _button(tr("ADMIN_DELETE_CASE"))
		delete_button.custom_minimum_size = Vector2(96, 38)
		delete_button.pressed.connect(_request_admin_case_delete.bind(case_id, SafeText.text(item.get("title"), case_id)))
		action_row.add_child(delete_button)


func _request_admin_case_delete(case_id: String, case_title: String) -> void:
	_admin_delete_confirmation.set_meta("case_id", case_id)
	_admin_delete_confirmation.dialog_text = tr("ADMIN_DELETE_CONFIRM") % case_title
	_admin_delete_confirmation.popup_centered()


func _confirm_admin_case_delete() -> void:
	APIService.delete_admin_case(str(_admin_delete_confirmation.get_meta("case_id", "")))
	if is_instance_valid(_admin_manage_status):
		_admin_manage_status.text = tr("ADMIN_DELETING_CASE")


func _on_admin_cases_load_failed(message: String) -> void:
	if is_instance_valid(_admin_manage_status):
		_admin_manage_status.text = message


func _on_admin_case_delete_finished(result: Dictionary) -> void:
	if not bool(result.get("success", false)):
		if is_instance_valid(_admin_manage_status):
			_admin_manage_status.text = str(result.get("message", tr("ADMIN_DELETE_FAILED")))
		return
	if not is_instance_valid(_admin_manage_status):
		return
	_admin_manage_status.text = tr("ADMIN_DELETE_SUCCESS")
	APIService.load_admin_cases()
	_load_filtered_cases()


func _open_case_admin() -> void:
	if not APIService.has_role("ADMIN"):
		return
	if not is_instance_valid(_admin_window):
		_build_case_admin_window()
	_admin_status.text = tr("ADMIN_SELECT_JSON")
	_admin_window.popup_centered(Vector2i(900, 650))


func _build_case_admin_window() -> void:
	_admin_window = Window.new()
	_admin_window.title = tr("ADMIN_WINDOW_TITLE")
	_admin_window.size = Vector2i(900, 650)
	_admin_window.min_size = Vector2i(560, 420)
	_admin_window.close_requested.connect(_admin_window.hide)
	_admin_window.theme = PIXEL_UI_STYLE.ui_theme()
	add_child(_admin_window)

	var paper_background := PanelContainer.new()
	paper_background.name = "AdminPaperBackground"
	paper_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper_background.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(0.0))
	paper_background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	paper_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_admin_window.add_child(paper_background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_admin_window.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	var heading := _label(tr("ADMIN_PUBLISH_HEADING"))
	heading.add_theme_font_size_override("font_size", 22)
	layout.add_child(heading)
	var instructions := _label(tr("ADMIN_PUBLISH_HELP"))
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(instructions)
	var file_row := HBoxContainer.new()
	layout.add_child(file_row)
	var load_file_button := _button(tr("ADMIN_LOAD_JSON"))
	load_file_button.pressed.connect(_open_admin_file_dialog)
	file_row.add_child(load_file_button)
	var manage_button := _button(tr("ADMIN_MANAGE_CASES"))
	manage_button.pressed.connect(_open_admin_manage_window)
	file_row.add_child(manage_button)
	var editor_label := _label(tr("ADMIN_CASE_CONTENT"))
	layout.add_child(editor_label)
	_admin_editor = TextEdit.new()
	_admin_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_admin_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_admin_editor.placeholder_text = tr("ADMIN_JSON_PLACEHOLDER")
	_admin_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_admin_editor.add_theme_font_size_override("font_size", 14)
	layout.add_child(_admin_editor)
	_admin_status = _label("")
	_admin_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_admin_status)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(actions)
	var cancel_button := _button(tr("UI_CLOSE"))
	cancel_button.pressed.connect(_admin_window.hide)
	actions.add_child(cancel_button)
	_admin_publish_button = _button(tr("ADMIN_PUBLISH_CASE"))
	_admin_publish_button.pressed.connect(_submit_admin_case)
	PIXEL_UI_STYLE.style_button(_admin_publish_button, true)
	actions.add_child(_admin_publish_button)

	_admin_file_dialog = FileDialog.new()
	_admin_file_dialog.title = tr("ADMIN_FILE_DIALOG_TITLE")
	_admin_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_admin_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_admin_file_dialog.add_filter("*.json", tr("ADMIN_JSON_FILES"))
	_admin_file_dialog.file_selected.connect(_load_admin_case_file)
	_admin_window.add_child(_admin_file_dialog)


func _open_admin_file_dialog() -> void:
	if is_instance_valid(_admin_file_dialog):
		_admin_file_dialog.popup_centered(Vector2i(800, 500))


func _load_admin_case_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		_admin_status.text = tr("ADMIN_FILE_NOT_FOUND")
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_admin_status.text = tr("ADMIN_FILE_READ_FAILED")
		return
	_admin_editor.text = file.get_as_text()
	_admin_status.text = tr("ADMIN_FILE_LOADED")


func _submit_admin_case() -> void:
	if not APIService.has_role("ADMIN"):
		_admin_window.hide()
		return
	var parsed: Variant = JSON.parse_string(_admin_editor.text)
	if not parsed is Dictionary:
		_admin_status.text = tr("ADMIN_INVALID_JSON")
		return
	_admin_publish_button.disabled = true
	_admin_status.text = tr("ADMIN_PUBLISHING")
	APIService.create_admin_case(parsed)


func _on_admin_case_create_finished(result: Dictionary) -> void:
	if is_instance_valid(_admin_publish_button):
		_admin_publish_button.disabled = false
	if not is_instance_valid(_admin_window) or not _admin_window.visible:
		return
	if not bool(result.get("success", false)):
		_admin_status.text = _admin_case_error_text(result)
		_admin_status.add_theme_color_override("font_color", Color("#A43D31"))
		return
	_admin_status.add_theme_color_override("font_color", Color("#3D6B4F"))
	var created: Variant = result.get("data", {})
	var created_title := str(created.get("title", "el expediente")) if created is Dictionary else "el expediente"
	_admin_status.text = tr("ADMIN_PUBLISHED") % created_title
	_admin_editor.clear()
	var category_index := _category_filter.get_selected_id()
	var difficulty_values := ["", "EASY", "MEDIUM", "HARD", "EXPERT"]
	APIService.load_case_library(
		CASE_CATEGORIES[category_index], difficulty_values[_difficulty_filter.get_selected_id()]
	)




func _admin_case_error_text(result: Dictionary) -> String:
	var message := str(result.get("message", "No se pudo publicar el caso."))
	var details: Variant = result.get("details", null)
	if details is Array and not details.is_empty():
		var lines := PackedStringArray([message])
		for detail: Variant in details:
			var text := str(detail).strip_edges()
			if not text.is_empty():
				lines.append("• " + text)
		return "\n".join(lines)
	if details is Dictionary and not details.is_empty():
		var errors: Variant = details.get("errors", null)
		if errors is Array and not errors.is_empty():
			var lines := PackedStringArray([message])
			for detail: Variant in errors:
				lines.append("• " + str(detail))
			return "\n".join(lines)
		return "%s\n%s" % [message, JSON.stringify(details)]
	return message

func _on_api_error(status_code: int, message: String) -> void:
	if not _cases_loading or message.strip_edges() == "NOT_IMPLEMENTED":
		return
	_cases_loading = false
	if status_code == 0 or message == "CONNECTION_ERROR":
		_status.text = tr("CASES_ERROR_CONNECTION")
	elif status_code == 401:
		_status.text = tr("CASES_ERROR_UNAUTHORIZED")
	elif status_code == 403:
		_status.text = tr("CASES_ERROR_FORBIDDEN")
	elif status_code == 404:
		_status.text = tr("CASES_ERROR_NOT_FOUND")
	elif status_code >= 500:
		_status.text = tr("CASES_ERROR_SERVER")
	else:
		_status.text = tr("CASES_ERROR_GENERIC")


func _on_offline_mode_changed(enabled: bool) -> void:
	if enabled and APIService.selected_mode == "versus":
		APIService.selected_mode = "classic"
		_pending_versus_login = false
		_update_mode_buttons()
	if not enabled or not _cases_loading:
		return
	_cases_loading = false
	_case_summaries.clear()
	_render_case_summaries()
	_status.text = tr("CASES_ERROR_CONNECTION")


## M2 stubs keep a neutral empty state instead of painting an error.
func _on_feature_unavailable(feature: String) -> void:
	if feature == "load_case_library":
		_status.text = tr("CASES_EMPTY")


## A logout empties the library: no case from the previous player stays listed.
func _on_logged_out() -> void:
	_update_auth_controls()
	if is_instance_valid(_admin_window):
		_admin_window.hide()
	_cases_loading = false
	for child in _case_list.get_children():
		child.queue_free()
	_status.text = tr("CASES_LOGIN_REQUIRED")


func _category_label(category: String) -> String:
	var keys := {
		"HOGAR": "CASES_HOME",
		"OFICINAS": "CASES_OFFICES",
		"TRABAJO": "CASES_WORK",
		"TURISTICO": "CASES_TOURIST",
		"EXTERIORES": "CASES_CAT_EXTERIORES",
		"MUSEO": "CASES_CAT_MUSEO",
		"MISTERIO": "CASES_CAT_MISTERIO",
		"HOTEL": "CASES_CAT_HOTEL",
		"TRANSPORTE": "CASES_CAT_TRANSPORTE",
		"TURISMO": "CASES_CAT_TURISMO",
		"MANSION": "CASES_CAT_MANSION",
		"OCIO": "CASES_CAT_OCIO",
		"CIENCIA": "CASES_CAT_CIENCIA",
		"CULTURA": "CASES_CAT_CULTURA",
		"CAMPO": "CASES_CAT_CAMPO",
		"HISTORIA": "CASES_CAT_HISTORIA",
		"ESPIONAJE": "CASES_CAT_ESPIONAJE",
		"NÁUTICA": "CASES_CAT_NAUTICA",
		"AVENTURA": "CASES_CAT_AVENTURA",
		"CRIMEN": "CASES_CAT_CRIMEN",
		"CINE": "CASES_CAT_CINE",
		"ESPACIO": "CASES_CAT_ESPACIO"
	}
	return tr(str(keys.get(category, "CASES_CATEGORY_UNKNOWN")))


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	var button_width := minf(140.0, maxf(92.0, text.length() * 7.0 + 28.0))
	button.custom_minimum_size = Vector2(button_width, 36)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(button)
	button.pivot_offset = Vector2(56, 18)
	UIManager.bind_hover(button)
	return button


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", MUTED)
	return label
