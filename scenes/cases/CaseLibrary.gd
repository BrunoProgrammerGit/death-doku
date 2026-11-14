extends Control

const GOLD := Color("#F39C12")
const MUTED := Color("#D0CFD4")
const PANEL := Color("#2A2A32")
const SafeText := preload("res://core/SafeText.gd")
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
var _case_list: VBoxContainer
var _status: Label
var _auth_modal: Window
var _tutorial_dialog: AcceptDialog
var _cases_loading := false
var _case_summaries: Array = []


func _ready() -> void:
	_build_interface()
	APIService.case_library_loaded.connect(_on_cases_loaded)
	APIService.auth_logged_out.connect(_on_logged_out)
	APIService.api_error.connect(_on_api_error)
	APIService.feature_unavailable.connect(_on_feature_unavailable)
	APIService.profile_stats_loaded.connect(_on_profile_stats_loaded)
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
	if APIService.feature_unavailable.is_connected(_on_feature_unavailable):
		APIService.feature_unavailable.disconnect(_on_feature_unavailable)
	if APIService.profile_stats_loaded.is_connected(_on_profile_stats_loaded):
		APIService.profile_stats_loaded.disconnect(_on_profile_stats_loaded)


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#121214")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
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
	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = tr("CASES_TITLE")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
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
	filter_scroll.add_child(filters)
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
	layout.add_child(modes)
	var classic := _button(tr("CASES_CLASSIC"))
	classic.pressed.connect(_set_mode.bind("classic"))
	modes.add_child(classic)
	var timed := _button(tr("CASES_TIMED"))
	timed.pressed.connect(_set_mode.bind("timed"))
	modes.add_child(timed)
	var versus := _button(tr("CASES_VERSUS"))
	versus.pressed.connect(_set_mode.bind("versus"))
	modes.add_child(versus)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_case_list = VBoxContainer.new()
	_case_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_case_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_case_list)
	_status = _label(tr("CASES_LOADING"))
	layout.add_child(_status)
	_auth_modal = load("res://scenes/user/AuthModal.tscn").instantiate() as Window
	add_child(_auth_modal)
	_tutorial_dialog = AcceptDialog.new()
	_tutorial_dialog.title = tr("MENU_HELP_TITLE")
	_tutorial_dialog.dialog_text = tr("TUTORIAL_TEXT")
	_tutorial_dialog.confirmed.connect(_on_tutorial_confirmed)
	add_child(_tutorial_dialog)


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
	if not _case_summaries.is_empty():
		_render_case_summaries()


func _render_case_summaries() -> void:
	for child in _case_list.get_children():
		child.queue_free()
	if _case_summaries.is_empty():
		_status.text = tr("CASES_EMPTY")
		return
	_status.text = (
		tr("OFFLINE_DEMO_STATUS")
		if APIService.offline_mode
		else "%d %s" % [_case_summaries.size(), tr("CASES_COUNT")]
	)
	for summary: Variant in _case_summaries:
		if not summary is Dictionary:
			continue
		_case_list.add_child(_case_row(summary))


func _case_row(summary: Dictionary) -> Control:
	var item := VBoxContainer.new()
	item.custom_minimum_size.y = 68
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_constant_override("separation", 6)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item.add_child(content)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 3)
	content.add_child(details)
	var title := _label(SafeText.text(summary.get("title"), tr("CASES_UNTITLED")))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#F2F0EA"))
	details.add_child(title)
	var metadata := _label(
		(
			"%s   ·   %d × %d"
			% [
				_category_label(SafeText.text(summary.get("category"), "")),
				SafeText.integer(summary.get("rows"), 0),
				SafeText.integer(summary.get("columns"), 0)
			]
		)
	)
	metadata.add_theme_font_size_override("font_size", 12)
	details.add_child(metadata)
	content.add_child(_difficulty_badge(SafeText.text(summary.get("difficulty"), "")))
	var open_button := _button(tr("CASES_OPEN"))
	var required_level := SafeText.integer(summary.get("requiredLevel"), 1)
	var locked := required_level > APIService.account_level
	if locked:
		open_button.text = tr("CASES_LOCKED")
		open_button.disabled = true
		open_button.tooltip_text = "%s: %d" % [tr("CASES_LEVEL_REQUIRED"), required_level]
	else:
		open_button.pressed.connect(_open_case.bind(summary))
	open_button.custom_minimum_size = Vector2(116, 42)
	content.add_child(open_button)
	var separator := HSeparator.new()
	separator.add_theme_color_override("separator", Color("#494951"))
	item.add_child(separator)
	return item


func _difficulty_badge(raw_difficulty: String) -> Control:
	var normalized := raw_difficulty.strip_edges().to_upper()
	var definition: Dictionary = DIFFICULTY_STYLES.get(
		normalized, {"label": "CASES_DIFFICULTY_UNKNOWN", "color": Color("#85858F")}
	)
	var accent: Color = definition["color"]
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent, 0.16)
	style.border_color = Color(accent, 0.58)
	style.set_border_width_all(1)
	style.set_corner_radius_all(20)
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
	button.custom_minimum_size = Vector2(120, 46)
	button.add_theme_color_override("font_color", Color("#E6E3DD"))
	button.add_theme_color_override("font_hover_color", GOLD)
	var normal := StyleBoxFlat.new()
	normal.bg_color = PANEL
	normal.border_color = Color("#494951")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.shadow_color = Color(0, 0, 0, 0.20)
	normal.shadow_size = 5
	normal.shadow_offset = Vector2(0, 2)
	var hovered := normal.duplicate() as StyleBoxFlat
	hovered.bg_color = Color("#383840")
	hovered.border_color = GOLD
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hovered)
	button.add_theme_stylebox_override("pressed", hovered)
	button.pivot_offset = Vector2(60, 23)
	UIManager.bind_hover(button)
	return button


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", MUTED)
	return label
