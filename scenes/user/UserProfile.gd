extends Control

const GOLD := Color("#94652A")
const MUTED := Color("#6E6259")
const INK := Color("#1E1815")
const DEFAULT_AVATAR: Texture2D = preload("res://assets/characters/default_character.svg")
const SafeText := preload("res://core/SafeText.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const PIXEL_ICON_SCRIPT = preload("res://scenes/board/PixelArtIcon.gd")

var _status: Label
var _profile_name: Label
var _profile_level: Label
var _profile_avatar: TextureRect
var _stats_list: VBoxContainer
var _achievements_list: VBoxContainer
var _ranking_list: VBoxContainer
var _content_layout: GridContainer
var _login_panel: PanelContainer
var _logout_button: Button
var _auth_modal: Window
var _edit_profile_button: Button
var _edit_profile_window: Window
var _edit_name: LineEdit
var _avatar_grid: GridContainer
var _avatar_button_group: ButtonGroup
var _avatar_buttons_by_path: Dictionary = {}
var _selected_avatar_path := ""
var _profile_data: Dictionary = {}
var _ranking_entries: Array = []
var _ranking_name_cache: Dictionary = {}
var _ranking_name_requests: Dictionary = {}
var _profile_save_pending := false
var _edit_status: Label
var _profile_stats: Dictionary = {}
var _case_title_cache: Dictionary = {}
var _case_titles_requested := false
var _avatar_options: Array[String] = [
	"res://assets/characters/default_character.svg",
	"res://Imagenes/Personajes/Personajes/Hombrees/Hombre1.png",
	"res://Imagenes/Personajes/Personajes/Hombrees/Hombre2.png",
	"res://Imagenes/Personajes/Personajes/Hombrees/Hombre3.png",
	"res://Imagenes/Personajes/Personajes/Hombrees/Hombre4.png",
	"res://Imagenes/Personajes/Personajes/Hombrees/Hombre5.png",
	"res://Imagenes/Personajes/Personajes/Mujeres/Mujer1.png",
	"res://Imagenes/Personajes/Personajes/Mujeres/Mujer2.png",
	"res://Imagenes/Personajes/Personajes/Mujeres/Mujer3.png",
	"res://Imagenes/Personajes/Personajes/Mujeres/Mujer4.png",
	"res://Imagenes/Personajes/Personajes/Mujeres/Mujer5.png"
]


func _ready() -> void:
	PIXEL_UI_STYLE.apply_theme(self)
	_build_interface()
	get_viewport().size_changed.connect(_update_responsive_layout)
	APIService.auth_login_succeeded.connect(_on_login_succeeded)
	APIService.auth_logged_out.connect(_on_logged_out)
	APIService.auth_logout_warning.connect(_on_logout_warning)
	APIService.profile_loaded.connect(_on_profile_loaded)
	APIService.profile_stats_loaded.connect(_on_stats_loaded)
	APIService.case_library_loaded.connect(_on_case_titles_loaded)
	APIService.achievements_loaded.connect(_on_achievements_loaded)
	APIService.ranking_loaded.connect(_on_ranking_loaded)
	APIService.public_display_name_loaded.connect(_on_public_display_name_loaded)
	APIService.api_error.connect(_on_api_error)
	APIService.feature_unavailable.connect(_on_feature_unavailable)
	_update_session_state()
	if APIService.has_session():
		_load_profile_data()


func _exit_tree() -> void:
	_disconnect_signal(APIService.auth_login_succeeded, _on_login_succeeded)
	_disconnect_signal(APIService.auth_logged_out, _on_logged_out)
	_disconnect_signal(APIService.auth_logout_warning, _on_logout_warning)
	_disconnect_signal(APIService.profile_loaded, _on_profile_loaded)
	_disconnect_signal(APIService.profile_stats_loaded, _on_stats_loaded)
	_disconnect_signal(APIService.case_library_loaded, _on_case_titles_loaded)
	_disconnect_signal(APIService.achievements_loaded, _on_achievements_loaded)
	_disconnect_signal(APIService.ranking_loaded, _on_ranking_loaded)
	_disconnect_signal(APIService.public_display_name_loaded, _on_public_display_name_loaded)
	_disconnect_signal(APIService.api_error, _on_api_error)
	_disconnect_signal(APIService.feature_unavailable, _on_feature_unavailable)


func _disconnect_signal(source: Signal, callback: Callable) -> void:
	if source.is_connected(callback):
		source.disconnect(callback)


func _return_to_case_library() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")
	if error != OK:
		push_error("Could not return to the case library: %s" % error_string(error))


func _open_history() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/user/History.tscn")
	if error != OK:
		push_error("Could not open profile history: %s" % error_string(error))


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
	title.text = tr("PROFILE_TITLE")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := _button(tr("UI_BACK"))
	back.pressed.connect(_return_to_case_library)
	header.add_child(back)
	_edit_profile_button = _button(tr("PROFILE_EDIT"))
	_edit_profile_button.pressed.connect(_open_edit_profile)
	header.add_child(_edit_profile_button)
	_logout_button = _button(tr("PROFILE_LOGOUT"))
	_logout_button.pressed.connect(_logout)
	header.add_child(_logout_button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_content_layout = GridContainer.new()
	_content_layout.columns = 2
	_content_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_layout.add_theme_constant_override("h_separation", 16)
	_content_layout.add_theme_constant_override("v_separation", 16)
	scroll.add_child(_content_layout)

	_login_panel = _panel()
	_login_panel.custom_minimum_size.x = 320
	_content_layout.add_child(_login_panel)
	var login_form := VBoxContainer.new()
	login_form.add_theme_constant_override("separation", 10)
	_login_panel.add_child(login_form)
	var login_title := _section_title(tr("PROFILE_LOGIN"))
	login_form.add_child(login_title)
	var sign_in := _button(tr("PROFILE_SIGN_IN"))
	sign_in.pressed.connect(_open_login_modal)
	login_form.add_child(sign_in)
	var register := _button(tr("PROFILE_REGISTER"))
	register.pressed.connect(_open_register_modal)
	login_form.add_child(register)
	_status = _field_label(tr("PROFILE_LOGIN_REQUIRED"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	login_form.add_child(_status)

	var profile_panel := _panel()
	profile_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_layout.add_child(profile_panel)
	var profile_box := VBoxContainer.new()
	profile_box.add_theme_constant_override("separation", 10)
	profile_panel.add_child(profile_box)
	_profile_avatar = TextureRect.new()
	_profile_avatar.texture = DEFAULT_AVATAR
	_profile_avatar.custom_minimum_size = Vector2(112, 112)
	_profile_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_profile_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_profile_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	profile_box.add_child(_profile_avatar)
	_profile_name = _section_title(tr("PROFILE_LOGIN_REQUIRED"))
	_profile_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	profile_box.add_child(_profile_name)
	_profile_level = _field_label("")
	_profile_level.add_theme_color_override("font_color", PIXEL_UI_STYLE.PRIMARY_BUTTON)
	_profile_level.add_theme_font_size_override("font_size", 18)
	profile_box.add_child(_profile_level)
	profile_box.add_child(_section_title(tr("PROFILE_STATISTICS")))
	_stats_list = VBoxContainer.new()
	_stats_list.add_child(_field_label(tr("PROFILE_NO_STATS")))
	profile_box.add_child(_stats_list)
	var history_button := _button(tr("MENU_HISTORY"))
	history_button.pressed.connect(_open_history)
	profile_box.add_child(history_button)

	var achievements_panel := _panel()
	achievements_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_layout.add_child(achievements_panel)
	var achievements_box := VBoxContainer.new()
	achievements_panel.add_child(achievements_box)
	achievements_box.add_child(_section_title(tr("PROFILE_ACHIEVEMENTS")))
	_achievements_list = VBoxContainer.new()
	_achievements_list.add_child(_field_label(tr("PROFILE_NO_ACHIEVEMENTS")))
	achievements_box.add_child(_achievements_list)

	var ranking_panel := _panel()
	ranking_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_layout.add_child(ranking_panel)
	var ranking_box := VBoxContainer.new()
	ranking_panel.add_child(ranking_box)
	ranking_box.add_child(_section_title(tr("PROFILE_RANKING")))
	_ranking_list = VBoxContainer.new()
	_ranking_list.add_child(_field_label(tr("PROFILE_NO_RANKING")))
	ranking_box.add_child(_ranking_list)

	_auth_modal = load("res://scenes/user/AuthModal.tscn").instantiate() as Window
	add_child(_auth_modal)
	_update_responsive_layout()


func _update_responsive_layout() -> void:
	if not is_instance_valid(_content_layout):
		return
	var narrow := get_viewport_rect().size.x < 800
	_content_layout.columns = 1 if narrow else 2
	_login_panel.custom_minimum_size.x = 0 if narrow else 320


func _open_edit_profile() -> void:
	if not APIService.has_session():
		return
	if not is_instance_valid(_edit_profile_window):
		_edit_profile_window = Window.new()
		_edit_profile_window.title = tr("PROFILE_EDIT")
		_edit_profile_window.size = Vector2i(520, 455)
		_edit_profile_window.min_size = Vector2i(440, 390)
		_edit_profile_window.close_requested.connect(_edit_profile_window.hide)
		_edit_profile_window.theme = PIXEL_UI_STYLE.ui_theme()
		add_child(_edit_profile_window)
		var paper := PanelContainer.new()
		paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		paper.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(0.0))
		paper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_edit_profile_window.add_child(paper)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 20)
		margin.add_theme_constant_override("margin_right", 20)
		margin.add_theme_constant_override("margin_top", 18)
		margin.add_theme_constant_override("margin_bottom", 18)
		paper.add_child(margin)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		margin.add_child(column)
		column.add_child(_section_title(tr("PROFILE_EDIT")))
		column.add_child(_field_label(tr("PROFILE_NAME")))
		_edit_name = LineEdit.new()
		_edit_name.max_length = 100
		column.add_child(_edit_name)
		column.add_child(_field_label(tr("PROFILE_AVATAR")))
		var avatar_scroll := ScrollContainer.new()
		avatar_scroll.custom_minimum_size = Vector2(0, 184)
		avatar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		avatar_scroll.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		column.add_child(avatar_scroll)
		_avatar_grid = GridContainer.new()
		_avatar_grid.columns = 5
		_avatar_grid.add_theme_constant_override("h_separation", 9)
		_avatar_grid.add_theme_constant_override("v_separation", 9)
		avatar_scroll.add_child(_avatar_grid)
		_avatar_button_group = ButtonGroup.new()
		_avatar_buttons_by_path.clear()
		_build_profile_avatar_grid()
		_edit_status = _field_label("")
		_edit_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(_edit_status)
		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_END
		column.add_child(actions)
		var cancel := _button(tr("UI_CANCEL"))
		cancel.pressed.connect(_edit_profile_window.hide)
		actions.add_child(cancel)
		var save := _button(tr("PROFILE_SAVE"))
		PIXEL_UI_STYLE.style_button(save, true)
		save.pressed.connect(_save_profile_edits)
		actions.add_child(save)
	_edit_name.text = SafeText.text(_profile_data.get("name"), "")
	var avatar := SafeText.text(_profile_data.get("avatar"), _avatar_options[0])
	_select_profile_avatar(avatar if _avatar_options.has(avatar) else _avatar_options[0])
	_edit_profile_window.popup_centered()


func _build_profile_avatar_grid() -> void:
	for index in range(_avatar_options.size()):
		var avatar_path := _avatar_options[index]
		var texture := load(avatar_path) as Texture2D if ResourceLoader.exists(avatar_path) else null
		if texture == null:
			push_warning("Could not load profile portrait: %s" % avatar_path)
			continue
		var avatar_button := Button.new()
		avatar_button.custom_minimum_size = Vector2(76, 76)
		avatar_button.icon = texture
		avatar_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		avatar_button.expand_icon = true
		avatar_button.tooltip_text = (
			tr("PROFILE_DEFAULT_AVATAR")
			if index == 0
			else "%s %d" % [tr("PROFILE_PORTRAIT"), index]
		)
		avatar_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		avatar_button.toggle_mode = true
		avatar_button.button_group = _avatar_button_group
		PIXEL_UI_STYLE.style_button(avatar_button)
		avatar_button.toggled.connect(_on_profile_avatar_toggled.bind(avatar_path))
		_avatar_grid.add_child(avatar_button)
		_avatar_buttons_by_path[avatar_path] = avatar_button


func _select_profile_avatar(avatar_path: String) -> void:
	_selected_avatar_path = avatar_path
	var selected_button := _avatar_buttons_by_path.get(avatar_path) as Button
	if selected_button != null:
		selected_button.button_pressed = true


func _on_profile_avatar_toggled(pressed: bool, avatar_path: String) -> void:
	if pressed:
		_selected_avatar_path = avatar_path


func _save_profile_edits() -> void:
	if not APIService.has_session():
		return
	var name := _edit_name.text.strip_edges()
	if name.is_empty():
		_edit_status.text = tr("PROFILE_NAME_REQUIRED")
		return
	_profile_save_pending = true
	_edit_status.text = tr("PROFILE_SAVING")
	APIService.update_profile(name, _selected_avatar_path)


func _open_login_modal() -> void:
	_auth_modal.call("open_modal")


func _open_register_modal() -> void:
	_auth_modal.call("open_register_modal")


func _update_session_state() -> void:
	var signed_in := APIService.has_session()
	_login_panel.visible = not signed_in
	_logout_button.visible = signed_in
	_edit_profile_button.visible = signed_in
	if not signed_in:
		_profile_name.text = tr("PROFILE_LOGIN_REQUIRED")
		_status.text = tr("PROFILE_LOGIN_REQUIRED")
	elif _profile_name.text == tr("PROFILE_LOGIN_REQUIRED"):
		_profile_name.text = tr("PROFILE_DEFAULT_NAME")


func _logout() -> void:
	APIService.logout()


## APIService already dropped the session and the selected case/mode: return to
## the signed-out view and empty every per-player block.
func _on_logged_out() -> void:
	_profile_data.clear()
	_profile_stats.clear()
	_case_title_cache.clear()
	_case_titles_requested = false
	_ranking_entries.clear()
	_ranking_name_cache.clear()
	_ranking_name_requests.clear()
	_profile_avatar.texture = DEFAULT_AVATAR
	_profile_level.text = ""
	_clear_children(_stats_list)
	_stats_list.add_child(_field_label(tr("PROFILE_NO_STATS")))
	_clear_children(_achievements_list)
	_achievements_list.add_child(_field_label(tr("PROFILE_NO_ACHIEVEMENTS")))
	_clear_children(_ranking_list)
	_ranking_list.add_child(_field_label(tr("PROFILE_NO_RANKING")))
	_update_session_state()


func _on_logout_warning() -> void:
	_status.text = tr("AUTH_LOGOUT_WARNING")


func _on_login_succeeded(_user: Dictionary) -> void:
	_update_session_state()
	_load_profile_data(false)


func _load_profile_data(include_profile: bool = true) -> void:
	if include_profile:
		APIService.load_current_user()
	APIService.load_user_stats()
	APIService.load_user_achievements()
	APIService.load_ranking(10)


func _on_profile_loaded(profile: Dictionary) -> void:
	_profile_data = profile.duplicate(true)
	if not _ranking_entries.is_empty():
		_on_ranking_loaded(_ranking_entries)
	if _profile_save_pending:
		_profile_save_pending = false
		if is_instance_valid(_edit_profile_window):
			_edit_profile_window.hide()
		UIManager.show_toast(tr("PROFILE_SAVED"), "success")
	var display_name := SafeText.text(profile.get("name"), "")
	if display_name.is_empty():
		display_name = tr("PROFILE_DEFAULT_NAME")
	_profile_name.text = display_name
	var avatar_path := SafeText.text(profile.get("avatar"), "")
	_profile_avatar.texture = DEFAULT_AVATAR
	if (
		(
			avatar_path.begins_with("res://assets/characters/")
			or avatar_path.begins_with("res://Imagenes/Personajes/")
		)
		and not avatar_path.contains("..")
		and ResourceLoader.exists(avatar_path)
	):
		_profile_avatar.texture = load(avatar_path) as Texture2D
	elif not avatar_path.is_empty():
		_profile_avatar.texture = DEFAULT_AVATAR


func _on_stats_loaded(stats: Dictionary) -> void:
	_profile_stats = stats.duplicate(true)
	_clear_children(_stats_list)
	var experience := SafeText.integer(stats.get("experience"), 0)
	var level := SafeText.integer(stats.get("level"), 0)
	if level < 1:
		level = _level_for_experience(experience)
	_profile_level.text = "%s · %s" % [_level_name(level), tr("PROFILE_LEVEL") % level]
	_add_stat(tr("PROFILE_CASES_SOLVED"), SafeText.integer(stats.get("solvedCases"), 0))
	_add_stat(
		tr("PROFILE_TOTAL_TIME"),
		_format_seconds(SafeText.integer(stats.get("totalTime"), 0))
	)
	_add_stat(tr("PROFILE_STREAK"), SafeText.integer(stats.get("streak"), 0))
	_add_stat(tr("PROFILE_EXPERIENCE"), experience)
	var best_times: Variant = stats.get("bestTimes", {})
	if best_times is Dictionary:
		for difficulty: Variant in best_times:
			_add_stat(
				"%s · %s" % [
					tr("PROFILE_BEST_TIME"),
					_localized_difficulty(SafeText.text(difficulty, ""))
				],
				best_times[difficulty]
			)
	elif best_times is Array:
		for entry: Variant in best_times:
			if entry is Dictionary:
				var case_id := SafeText.text(entry.get("caseId"), "")
				var mode := _localized_mode(SafeText.text(entry.get("mode"), ""))
				var seconds := SafeText.integer(entry.get("bestTimeSeconds"), -1)
				if case_id.is_empty() or mode.is_empty() or seconds < 0:
					continue
				var case_title := SafeText.text(_case_title_cache.get(case_id, ""), "")
				if case_title.is_empty():
					case_title = tr("PROFILE_CASE_UNKNOWN")
				_add_stat(
					"%s · %s · %s" % [tr("PROFILE_BEST_TIME"), mode, case_title],
					_format_seconds(seconds)
				)
		if not _case_titles_requested:
			_case_titles_requested = true
			APIService.load_case_library()


func _on_case_titles_loaded(case_summaries: Array) -> void:
	for summary: Variant in case_summaries:
		if not summary is Dictionary:
			continue
		var case_id := SafeText.text(summary.get("id"), "")
		var case_title := SafeText.text(summary.get("title"), "")
		if not case_id.is_empty() and not case_title.is_empty():
			_case_title_cache[case_id] = case_title
	if not _profile_stats.is_empty():
		_on_stats_loaded(_profile_stats)


func _on_achievements_loaded(achievements: Array) -> void:
	_clear_children(_achievements_list)
	if achievements.is_empty():
		_achievements_list.add_child(_field_label(tr("PROFILE_NO_ACHIEVEMENTS")))
		return
	for achievement: Variant in achievements:
		if not achievement is Dictionary:
			continue
		var code := SafeText.text(achievement.get("code"), "").to_upper()
		var title := tr("MEDAL_" + code) if not code.is_empty() else SafeText.text(achievement.get("name"), tr("PROFILE_ACHIEVEMENT"))
		var description := tr("MEDAL_DESC_" + code) if not code.is_empty() else SafeText.text(achievement.get("description"), "")
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override(
			"panel",
			PIXEL_UI_STYLE.flat_panel(Color("#FAF6EC"), 8.0, Color("#C8BFA8"), Vector2.ZERO)
		)
		_achievements_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var icon = PIXEL_ICON_SCRIPT.new()
		icon.kind = _achievement_icon_kind(code)
		icon.custom_minimum_size = Vector2(32, 32)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 2)
		row.add_child(text)
		var title_label := _field_label(title)
		title_label.add_theme_color_override("font_color", INK)
		title_label.add_theme_font_size_override("font_size", 16)
		text.add_child(title_label)
		if not description.is_empty():
			var description_label := _field_label(description)
			description_label.add_theme_font_size_override("font_size", 13)
			text.add_child(description_label)


func _achievement_icon_kind(code: String) -> String:
	match code:
		"FIRST_WIN":
			return "achievement_trophy"
		"XP_100":
			return "achievement_star"
		"XP_250":
			return "achievement_bulb"
		"XP_500":
			return "achievement_brain"
		"XP_1000":
			return "achievement_expert"
		"WINS_3", "WINS_5", "WINS_10", "WINS_25", "STREAK_3", "STREAK_7":
			return "achievement_medal"
		_:
			return "achievement_star"


func _on_ranking_loaded(entries: Array) -> void:
	_ranking_entries = entries.duplicate(true)
	_clear_children(_ranking_list)
	if entries.is_empty():
		_ranking_list.add_child(_field_label(tr("PROFILE_NO_RANKING")))
		return
	for index in entries.size():
		var entry: Variant = entries[index]
		if not entry is Dictionary:
			continue
		var user_id := SafeText.text(entry.get("userId"), "")
		var rank := SafeText.integer(entry.get("rank"), index + 1)
		var username := SafeText.text(entry.get("displayName"), "")
		if username.is_empty() and not user_id.is_empty() and user_id == APIService.current_user_id:
			username = SafeText.text(_profile_data.get("name"), tr("PROFILE_DEFAULT_NAME"))
		if username.is_empty():
			username = SafeText.text(_ranking_name_cache.get(user_id), "")
		if username.is_empty():
			username = tr("PROFILE_RANK_PLAYER") % rank
			if (
				not user_id.is_empty()
				and not _ranking_name_requests.has(user_id)
				and user_id != APIService.current_user_id
			):
				_ranking_name_requests[user_id] = true
				APIService.load_public_display_name(user_id)
		var score := SafeText.integer(
			entry.get("score"), SafeText.integer(entry.get("experience"), SafeText.integer(entry.get("xp"), 0))
		)
		var rank_label := _field_label("%d. %s — %d XP" % [rank, username, score])
		rank_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_ranking_list.add_child(rank_label)


func _on_public_display_name_loaded(user_id: String, display_name: String) -> void:
	var safe_name := display_name.strip_edges()
	if not safe_name.is_empty():
		_ranking_name_cache[user_id] = safe_name
	if not _ranking_entries.is_empty():
		_on_ranking_loaded(_ranking_entries)


func _level_for_experience(experience: int) -> int:
	var thresholds: Array[int] = [
		0, 50, 100, 150, 200, 300, 425, 575, 750, 950,
		1200, 1500, 1850, 2250, 2700, 3200, 3750, 4350, 5000, 5700
	]
	var level := 1
	for index in range(1, thresholds.size()):
		if experience < thresholds[index]:
			break
		level = index + 1
	return level


func _level_name(level: int) -> String:
	if level >= 18:
		return tr("PROFILE_LEVEL_LEGEND")
	if level >= 14:
		return tr("PROFILE_LEVEL_MASTER")
	if level >= 10:
		return tr("PROFILE_LEVEL_EXPERT")
	if level >= 6:
		return tr("PROFILE_LEVEL_DETECTIVE")
	if level >= 3:
		return tr("PROFILE_LEVEL_INVESTIGATOR")
	return tr("PROFILE_LEVEL_ROOKIE")


func _on_api_error(status_code: int, message: String) -> void:
	if message.strip_edges() == "NOT_IMPLEMENTED":
		return
	if status_code == 401:
		_update_session_state()
	if _profile_save_pending:
		_profile_save_pending = false
		if is_instance_valid(_edit_status):
			_edit_status.text = tr("PROFILE_SAVE_FAILED")
	elif _login_panel.visible:
		_status.text = message


## M2 stubs keep a neutral empty state instead of painting an error.
func _on_feature_unavailable(feature: String) -> void:
	match feature:
		"load_user_stats":
			_clear_children(_stats_list)
			_stats_list.add_child(_field_label(tr("PROFILE_NO_STATS")))
		"load_user_achievements":
			_clear_children(_achievements_list)
			_achievements_list.add_child(_field_label(tr("PROFILE_NO_ACHIEVEMENTS")))
		"load_ranking":
			_clear_children(_ranking_list)
			_ranking_list.add_child(_field_label(tr("PROFILE_NO_RANKING")))


func _add_stat(label_text: String, value: Variant) -> void:
	_stats_list.add_child(_field_label("%s: %s" % [label_text, SafeText.display(value, "—")]))


func _format_seconds(total_seconds: int) -> String:
	var hours := int(total_seconds / 3600)
	var minutes := int((total_seconds % 3600) / 60)
	var seconds := total_seconds % 60
	return "%02d:%02d:%02d" % [hours, minutes, seconds]


func _localized_difficulty(raw_difficulty: String) -> String:
	match raw_difficulty.strip_edges().to_upper():
		"EASY", "FACIL", "FÁCIL":
			return tr("CASES_EASY")
		"MEDIUM", "MEDIO", "MEDIA":
			return tr("CASES_MEDIUM")
		"HARD", "DIFICIL", "DIFÍCIL":
			return tr("CASES_HARD")
	if raw_difficulty.strip_edges().is_empty():
		return tr("CASES_ANY_DIFFICULTY")
	return raw_difficulty.strip_edges()


func _localized_mode(raw_mode: String) -> String:
	match raw_mode.strip_edges().to_upper():
		"CLASSIC":
			return tr("CASES_MODE_CLASSIC")
		"TIMED":
			return tr("CASES_MODE_TIMED")
		"VERSUS":
			return tr("CASES_MODE_VERSUS")
	return raw_mode.strip_edges()


func _clear_children(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(12.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return panel


func _section_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", INK)
	return label


func _field_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", MUTED)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(120, 36)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(button)
	UIManager.bind_hover(button)
	return button
