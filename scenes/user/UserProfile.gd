extends Control

const GOLD := Color("#F39C12")
const MUTED := Color("#D0CFD4")
const PANEL := Color("#2A2A32")
const DEFAULT_AVATAR: Texture2D = preload("res://assets/characters/default_character.svg")
const SafeText := preload("res://core/SafeText.gd")

var _status: Label
var _profile_name: Label
var _profile_avatar: TextureRect
var _stats_list: VBoxContainer
var _achievements_list: VBoxContainer
var _ranking_list: VBoxContainer
var _content_layout: GridContainer
var _login_panel: PanelContainer
var _logout_button: Button
var _auth_modal: Window


func _ready() -> void:
	_build_interface()
	get_viewport().size_changed.connect(_update_responsive_layout)
	APIService.auth_login_succeeded.connect(_on_login_succeeded)
	APIService.auth_logged_out.connect(_on_logged_out)
	APIService.auth_logout_warning.connect(_on_logout_warning)
	APIService.profile_loaded.connect(_on_profile_loaded)
	APIService.profile_stats_loaded.connect(_on_stats_loaded)
	APIService.achievements_loaded.connect(_on_achievements_loaded)
	APIService.ranking_loaded.connect(_on_ranking_loaded)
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
	_disconnect_signal(APIService.achievements_loaded, _on_achievements_loaded)
	_disconnect_signal(APIService.ranking_loaded, _on_ranking_loaded)
	_disconnect_signal(APIService.api_error, _on_api_error)
	_disconnect_signal(APIService.feature_unavailable, _on_feature_unavailable)


func _disconnect_signal(source: Signal, callback: Callable) -> void:
	if source.is_connected(callback):
		source.disconnect(callback)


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
	title.text = tr("PROFILE_TITLE")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := _button(tr("UI_BACK"))
	back.pressed.connect(
		func(): get_tree().change_scene_to_file("res://scenes/cases/CaseLibrary.tscn")
	)
	header.add_child(back)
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
	profile_box.add_child(_profile_avatar)
	_profile_name = _section_title(tr("PROFILE_LOGIN_REQUIRED"))
	profile_box.add_child(_profile_name)
	profile_box.add_child(_section_title(tr("PROFILE_STATISTICS")))
	_stats_list = VBoxContainer.new()
	_stats_list.add_child(_field_label(tr("PROFILE_NO_STATS")))
	profile_box.add_child(_stats_list)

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


func _open_login_modal() -> void:
	_auth_modal.call("open_modal")


func _open_register_modal() -> void:
	_auth_modal.call("open_register_modal")


func _update_session_state() -> void:
	var signed_in := APIService.has_session()
	_login_panel.visible = not signed_in
	_logout_button.visible = signed_in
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
	_profile_avatar.texture = DEFAULT_AVATAR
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
	var display_name := SafeText.text(profile.get("name"), "")
	if display_name.is_empty():
		display_name = SafeText.text(profile.get("username"), "")
	if display_name.is_empty():
		display_name = tr("PROFILE_DEFAULT_NAME")
	_profile_name.text = display_name
	var avatar_path := SafeText.text(profile.get("avatar"), "")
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
	_clear_children(_stats_list)
	_add_stat(tr("PROFILE_CASES_SOLVED"), SafeText.integer(stats.get("solvedCases"), 0))
	_add_stat(
		tr("PROFILE_TOTAL_TIME"),
		_format_seconds(SafeText.integer(stats.get("totalTime"), 0))
	)
	_add_stat(tr("PROFILE_STREAK"), SafeText.integer(stats.get("streak"), 0))
	_add_stat(tr("PROFILE_EXPERIENCE"), SafeText.integer(stats.get("experience"), 0))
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
				_add_stat(
					(
						"%s · %s"
						% [
							tr("PROFILE_BEST_TIME"),
							SafeText.text(
								entry.get("caseTitle"),
								_localized_difficulty(SafeText.text(entry.get("difficulty"), ""))
							)
						]
					),
					entry.get("time", "")
				)


func _on_achievements_loaded(achievements: Array) -> void:
	_clear_children(_achievements_list)
	if achievements.is_empty():
		_achievements_list.add_child(_field_label(tr("PROFILE_NO_ACHIEVEMENTS")))
		return
	for achievement: Variant in achievements:
		if not achievement is Dictionary:
			continue
		var title := SafeText.text(achievement.get("title"), "")
		if title.is_empty():
			title = SafeText.text(achievement.get("name"), tr("PROFILE_ACHIEVEMENT"))
		var description := SafeText.text(achievement.get("description"), "")
		var label_text := "★ %s" % title
		if not description.is_empty():
			label_text = "★ %s\n%s" % [title, description]
		var label := _field_label(label_text)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_achievements_list.add_child(label)


func _on_ranking_loaded(entries: Array) -> void:
	_clear_children(_ranking_list)
	if entries.is_empty():
		_ranking_list.add_child(_field_label(tr("PROFILE_NO_RANKING")))
		return
	for index in entries.size():
		var entry: Variant = entries[index]
		if not entry is Dictionary:
			continue
		var username := SafeText.text(entry.get("username"), "")
		if username.is_empty():
			username = SafeText.text(entry.get("name"), tr("PROFILE_DEFAULT_NAME"))
		var experience := SafeText.integer(entry.get("experience"), SafeText.integer(entry.get("xp"), 0))
		_ranking_list.add_child(_field_label("%d. %s — %d XP" % [index + 1, username, experience]))


func _on_api_error(status_code: int, message: String) -> void:
	if message.strip_edges() == "NOT_IMPLEMENTED":
		return
	if status_code == 401:
		_update_session_state()
	if _login_panel.visible:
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


func _clear_children(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	style.border_color = Color("#494951")
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.24)
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _section_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", GOLD)
	return label


func _field_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", MUTED)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(130, 46)
	button.add_theme_color_override("font_color", Color("#E6E3DD"))
	button.add_theme_color_override("font_hover_color", GOLD)
	var normal := StyleBoxFlat.new()
	normal.bg_color = PANEL
	normal.border_color = Color("#494951")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#383840")
	hover.border_color = GOLD
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	UIManager.bind_hover(button)
	return button
