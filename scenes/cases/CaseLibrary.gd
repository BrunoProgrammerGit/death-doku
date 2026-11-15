extends Control

const GOLD := Color("#94652A")
const MUTED := Color("#625E58")
const INK := Color("#222222")
const SafeText := preload("res://core/SafeText.gd")
const OfflineDemoCase := preload("res://data/OfflineDemoCase.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const CASE_CATEGORIES := ["", "HOGAR", "OFICINAS", "TRABAJO", "TURISTICO"]
const CASE_CATEGORY_KEYS := [
	"CASES_ALL_CATEGORIES", "CASES_HOME", "CASES_OFFICES", "CASES_WORK", "CASES_TOURIST"
]
const DIFFICULTY_STYLES := {
	"EASY": {"label": "CASES_EASY", "color": Color("#55B879")},
	"FACIL": {"label": "CASES_EASY", "color": Color("#55B879")},
	"MEDIUM": {"label": "CASES_MEDIUM", "color": Color("#E6B84A")},
	"MEDIO": {"label": "CASES_MEDIUM", "color": Color("#E6B84A")},
	"HARD": {"label": "CASES_HARD", "color": Color("#E74C3C")},
	"DIFICIL": {"label": "CASES_HARD", "color": Color("#E74C3C")}
}

var _category_filter: OptionButton
var _difficulty_filter: OptionButton
var _case_list: GridContainer
var _case_scroll: ScrollContainer
var _status: Label
var _auth_modal: Window
var _tutorial_dialog: AcceptDialog
var _cases_loading := false
var _case_summaries: Array = []


func _ready() -> void:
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
	_case_summaries = [OfflineDemoCase.load_summary()]
	if _case_summaries[0].is_empty():
		_case_summaries.clear()
	else:
		_render_case_summaries()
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
	var tutorial := _button(tr("UI_TUTORIAL"))
	tutorial.pressed.connect(_show_tutorial)
	header.add_child(tutorial)
	var sign_in := _button(tr("PROFILE_SIGN_IN"))
	sign_in.pressed.connect(_open_auth)
	header.add_child(sign_in)
	var profile_button := _button(tr("UI_PROFILE"))
	profile_button.pressed.connect(
		func(): get_tree().change_scene_to_file("res://scenes/user/UserProfile.tscn")
	)
	header.add_child(profile_button)
	var back := _button(tr("UI_BACK"))
	back.pressed.connect(
		func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	)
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
	filter_panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(8.0))
	filter_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	filter_scroll.add_child(filter_panel)
	filter_panel.add_child(filters)
	var category_label := _label(tr("CASES_CATEGORY"))
	filters.add_child(category_label)
	_category_filter = OptionButton.new()
	for index in CASE_CATEGORY_KEYS.size():
		_category_filter.add_item(tr(CASE_CATEGORY_KEYS[index]), index)
	_category_filter.item_selected.connect(_load_filtered_cases)
	filters.add_child(_category_filter)
	var difficulty_label := _label(tr("CASES_DIFFICULTY"))
	filters.add_child(difficulty_label)
	_difficulty_filter = OptionButton.new()
	_difficulty_filter.add_item(tr("CASES_ANY_DIFFICULTY"), 0)
	_difficulty_filter.add_item(tr("CASES_EASY"), 1)
	_difficulty_filter.add_item(tr("CASES_MEDIUM"), 2)
	_difficulty_filter.add_item(tr("CASES_HARD"), 3)
	_difficulty_filter.item_selected.connect(_load_filtered_cases)
	filters.add_child(_difficulty_filter)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	var modes_panel := PanelContainer.new()
	modes_panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(6.0))
	modes_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layout.add_child(modes_panel)
	modes_panel.add_child(modes)
	var classic := _button(tr("CASES_CLASSIC"))
	classic.pressed.connect(_set_mode.bind("classic"))
	modes.add_child(classic)
	var timed := _button(tr("CASES_TIMED"))
	timed.pressed.connect(_set_mode.bind("timed"))
	modes.add_child(timed)
	var versus := _button(tr("CASES_VERSUS"))
	versus.pressed.connect(_set_mode.bind("versus"))
	modes.add_child(versus)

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
	_status = _label(tr("CASES_LOADING"))
	layout.add_child(_status)
	_auth_modal = load("res://scenes/user/AuthModal.tscn").instantiate() as Window
	add_child(_auth_modal)
	_tutorial_dialog = AcceptDialog.new()
	_tutorial_dialog.title = tr("MENU_HELP_TITLE")
	_tutorial_dialog.dialog_text = tr("TUTORIAL_TEXT")
	_tutorial_dialog.confirmed.connect(_on_tutorial_confirmed)
	add_child(_tutorial_dialog)
	var tutorial_label := _tutorial_dialog.get_label()
	tutorial_label.add_theme_font_override("font", PIXEL_UI_STYLE.ui_theme().default_font)
	tutorial_label.add_theme_color_override("font_color", INK)
	tutorial_label.add_theme_font_size_override("font_size", 15)
	var tutorial_ok := _tutorial_dialog.get_ok_button()
	tutorial_ok.add_theme_stylebox_override("normal", PIXEL_UI_STYLE.button(Color.WHITE))
	tutorial_ok.add_theme_stylebox_override("hover", PIXEL_UI_STYLE.button(Color("#FFF0CF")))
	tutorial_ok.add_theme_color_override("font_color", INK)


func _load_filtered_cases(_selected_index: int = 0) -> void:
	var category_index := _category_filter.get_selected_id()
	var difficulty_index := _difficulty_filter.get_selected_id()
	var difficulty_values := ["", "EASY", "MEDIUM", "HARD"]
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
	var summaries_to_render := _case_summaries.duplicate(true)
	var demo_summary := OfflineDemoCase.load_summary()
	if not demo_summary.is_empty() and _should_include_demo_case(demo_summary):
		var demo_id := SafeText.text(demo_summary.get("id"), "")
		var already_listed := false
		for summary: Variant in summaries_to_render:
			if summary is Dictionary and SafeText.text(summary.get("id"), "") == demo_id:
				already_listed = true
				break
		if not already_listed:
			summaries_to_render.append(demo_summary)
	if summaries_to_render.is_empty():
		_status.text = tr("CASES_EMPTY")
		return
	_status.text = (
		tr("OFFLINE_DEMO_STATUS")
		if APIService.offline_mode
		else "%d %s" % [summaries_to_render.size(), tr("CASES_COUNT")]
	)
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


func _should_include_demo_case(summary: Dictionary) -> bool:
	if APIService.offline_mode:
		return true
	var category_index := _category_filter.get_selected_id()
	var difficulty_index := _difficulty_filter.get_selected_id()
	var selected_category: String = CASE_CATEGORIES[category_index]
	var difficulty_values: Array[String] = ["", "EASY", "MEDIUM", "HARD"]
	return (
		(selected_category.is_empty() or selected_category == SafeText.text(summary.get("category"), ""))
		and (
			difficulty_values[difficulty_index].is_empty()
			or difficulty_values[difficulty_index] == SafeText.text(summary.get("difficulty"), "")
		)
	)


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
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#F8F3E8")
	style.border_color = accent.darkened(0.12)
	style.set_border_width_all(2)
	style.set_corner_radius_all(0)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	badge.add_theme_stylebox_override("panel", style)
	var label := _label(tr(str(definition["label"])))
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", accent)
	badge.add_child(label)
	return badge


func _open_case(summary: Dictionary) -> void:
	APIService.selected_case = summary
	get_tree().change_scene_to_file("res://scenes/board/GameBoard.tscn")


func _set_mode(mode: String) -> void:
	if APIService.offline_mode and mode == "versus":
		UIManager.show_toast(tr("OFFLINE_VERSUS_UNAVAILABLE"), "info")
		mode = "classic"
	APIService.selected_mode = mode
	var labels := {
		"classic": tr("CASES_MODE_CLASSIC"),
		"timed": tr("CASES_MODE_TIMED"),
		"versus": tr("CASES_MODE_VERSUS")
	}
	_status.text = "%s: %s" % [tr("CASES_MODE_SELECTED"), labels[mode]]


func _open_auth() -> void:
	_auth_modal.call("open_modal")


func _show_tutorial() -> void:
	_tutorial_dialog.popup_centered()


func _on_tutorial_confirmed() -> void:
	if not APIService.access_token.is_empty():
		APIService.set_tutorial_completed(true)



func _on_api_error(status_code: int, message: String) -> void:
	if not _cases_loading or message.strip_edges() == "NOT_IMPLEMENTED":
		return
	_cases_loading = false
	if status_code == 0 or message == "CONNECTION_ERROR":
		if _show_offline_demo_case():
			return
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


func _show_offline_demo_case() -> bool:
	var summary := OfflineDemoCase.load_summary()
	if summary.is_empty():
		return false
	_case_summaries = [summary]
	_render_case_summaries()
	return true


func _on_offline_mode_changed(enabled: bool) -> void:
	if not enabled or not _cases_loading:
		return
	if _show_offline_demo_case():
		_cases_loading = false


## M2 stubs keep a neutral empty state instead of painting an error.
func _on_feature_unavailable(feature: String) -> void:
	if feature == "load_case_library":
		_status.text = tr("CASES_EMPTY")


## A logout empties the library: no case from the previous player stays listed.
func _on_logged_out() -> void:
	_cases_loading = false
	for child in _case_list.get_children():
		child.queue_free()
	_status.text = tr("CASES_EMPTY")


func _category_label(category: String) -> String:
	var keys := {
		"HOGAR": "CASES_HOME",
		"OFICINAS": "CASES_OFFICES",
		"TRABAJO": "CASES_WORK",
		"TURISTICO": "CASES_TOURIST"
	}
	return tr(str(keys.get(category, "CASES_CATEGORY_UNKNOWN")))


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	var button_width := minf(140.0, maxf(92.0, text.length() * 7.0 + 28.0))
	button.custom_minimum_size = Vector2(button_width, 36)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_stylebox_override("normal", PIXEL_UI_STYLE.button(Color.WHITE))
	button.add_theme_stylebox_override("hover", PIXEL_UI_STYLE.button(Color("#FFF0CF")))
	button.add_theme_stylebox_override("pressed", PIXEL_UI_STYLE.button(Color("#E8D0A2")))
	button.pivot_offset = Vector2(56, 18)
	UIManager.bind_hover(button)
	return button


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", MUTED)
	return label
