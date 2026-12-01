extends Control

const INK := Color("#1E1815")
const MUTED := Color("#6E6259")
const PAPER := Color("#FAF6EC")
const MANILA := Color("#E6C792")
const GOLD := Color("#94652A")
const BORDER := Color("#2B211B")
const LocalPlayerData = preload("res://scenes/user/LocalPlayerData.gd")
const SafeText = preload("res://core/SafeText.gd")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")

@export_enum("achievements", "leaderboard", "history") var screen_type := "achievements"

var _content: VBoxContainer
var _entries: Array = []
var _remote_achievements: Array = []
var _remote_ranking: Array = []
var _remote_history: Array = []
var _case_titles: Dictionary = {}


func _ready() -> void:
	PIXEL_UI_STYLE.apply_theme(self)
	_build_interface()
	APIService.achievements_loaded.connect(_on_achievements_loaded)
	APIService.ranking_loaded.connect(_on_ranking_loaded)
	APIService.history_loaded.connect(_on_history_loaded)
	APIService.case_library_loaded.connect(_on_case_library_loaded)
	_load_screen_data()


func _exit_tree() -> void:
	_disconnect(APIService.achievements_loaded, _on_achievements_loaded)
	_disconnect(APIService.ranking_loaded, _on_ranking_loaded)
	_disconnect(APIService.history_loaded, _on_history_loaded)
	_disconnect(APIService.case_library_loaded, _on_case_library_loaded)


func _disconnect(source: Signal, callback: Callable) -> void:
	if source.is_connected(callback):
		source.disconnect(callback)


func _build_interface() -> void:
	PIXEL_UI_STYLE.add_background(self, 0.42, true)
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
	var header_panel := _panel(PAPER)
	layout.add_child(header_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header_panel.add_child(header)
	var title := Label.new()
	title.text = _title()
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := _button(tr("UI_BACK"))
	back.pressed.connect(_return_to_menu)
	header.add_child(back)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var sheet := _panel(Color("#FAF6EC"))
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(sheet)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	sheet.add_child(_content)


func _load_screen_data() -> void:
	match screen_type:
		"achievements":
			_remote_achievements = LocalPlayerData.cached_array("achievements")
			_render_achievements()
			if APIService.has_session():
				APIService.load_user_achievements()
		"leaderboard":
			_remote_ranking = LocalPlayerData.cached_array("ranking")
			_render_leaderboard()
			if APIService.has_session():
				APIService.load_ranking(10)
		"history":
			for entry: Variant in LocalPlayerData.history():
				if entry is Dictionary:
					var case_id := SafeText.text(entry.get("caseId"), "")
					var title := SafeText.text(entry.get("title"), "")
					if not case_id.is_empty() and not title.is_empty():
						_case_titles[case_id] = title
			_remote_history = LocalPlayerData.cached_array("history")
			_render_history()
			if APIService.has_session():
				APIService.load_match_history()
				APIService.load_case_library()


func _title() -> String:
	match screen_type:
		"achievements":
			return tr("PROFILE_ACHIEVEMENTS")
		"leaderboard":
			return tr("MENU_LEADERBOARD")
		"history":
			return tr("MENU_HISTORY")
	return ""


func _return_to_menu() -> void:
	var destination := (
		"res://scenes/user/UserProfile.tscn"
		if screen_type == "history"
		else "res://scenes/main_menu/main_menu.tscn"
	)
	var error := get_tree().change_scene_to_file(destination)
	if error != OK:
		push_error("Could not return from journal screen: %s" % error_string(error))


func _on_achievements_loaded(entries: Array) -> void:
	_remote_achievements = entries.duplicate(true)
	LocalPlayerData.cache_array("achievements", _remote_achievements)
	if screen_type == "achievements":
		_render_achievements()


func _on_ranking_loaded(entries: Array) -> void:
	_remote_ranking = entries.duplicate(true)
	LocalPlayerData.cache_array("ranking", _remote_ranking)
	if screen_type == "leaderboard":
		_render_leaderboard()


func _on_history_loaded(entries: Array) -> void:
	_remote_history = entries.duplicate(true)
	LocalPlayerData.cache_array("history", _remote_history)
	if screen_type == "history":
		_render_history()


func _on_case_library_loaded(cases: Array) -> void:
	for case_value: Variant in cases:
		if case_value is Dictionary:
			var case_id := SafeText.text(case_value.get("id"), "")
			var title := SafeText.text(case_value.get("title"), "")
			if not case_id.is_empty() and not title.is_empty():
				_case_titles[case_id] = title
	if screen_type == "history":
		_render_history()


func _render_achievements() -> void:
	_clear_content()
	var local_achievements := [
		{
			"code": "first_case",
			"title_key": "JOURNAL_ACHIEVEMENT_FIRST",
			"description_key": "JOURNAL_ACHIEVEMENT_FIRST_DESC",
			"unlocked": LocalPlayerData.solved_cases() > 0
		},
		{
			"code": "five_cases",
			"title_key": "JOURNAL_ACHIEVEMENT_FIVE",
			"description_key": "JOURNAL_ACHIEVEMENT_FIVE_DESC",
			"unlocked": LocalPlayerData.solved_cases() >= 5
		},
		{
			"code": "tutorial",
			"title_key": "JOURNAL_ACHIEVEMENT_TUTORIAL",
			"description_key": "JOURNAL_ACHIEVEMENT_TUTORIAL_DESC",
			"unlocked": LocalPlayerData.tutorial_completed()
		}
	]
	var seen_codes: Dictionary = {}
	for achievement: Dictionary in local_achievements:
		seen_codes[achievement["code"]] = true
		_add_achievement_card(
			tr(str(achievement["title_key"])),
			tr(str(achievement["description_key"])),
			bool(achievement["unlocked"])
		)
	for entry: Variant in _remote_achievements:
		if not entry is Dictionary:
			continue
		var code := SafeText.text(entry.get("code"), "")
		if seen_codes.has(code):
			continue
		var title := SafeText.text(entry.get("name"), SafeText.text(entry.get("title"), tr("PROFILE_ACHIEVEMENT")))
		var description := SafeText.text(entry.get("description"), "")
		_add_achievement_card(title, description, true)
	if _remote_achievements.is_empty() and not APIService.has_session():
		_add_note(tr("JOURNAL_OFFLINE_NOTE"))


func _add_achievement_card(title: String, description: String, unlocked: bool) -> void:
	var card := _panel(Color("#FAF6EC") if not unlocked else Color("#FBF4E4"), GOLD if unlocked else BORDER)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = _achievement_icon(unlocked)
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var title_label := _label(title, 16, INK)
	text.add_child(title_label)
	var description_label := _label(description, 13, MUTED)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(description_label)
	var state := _label(
		tr("JOURNAL_UNLOCKED") if unlocked else tr("JOURNAL_LOCKED"),
		12,
		GOLD if unlocked else MUTED
	)
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(state)
	if not unlocked:
		icon.modulate = Color(0.55, 0.55, 0.55, 0.72)


func _achievement_icon(unlocked: bool) -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var color := Color("#D69A36") if unlocked else Color("#77716A")
	for y in range(2, 12):
		for x in range(3, 13):
			if (x + y) % 3 != 0 or y in [2, 11]:
				image.set_pixel(x, y, color)
	for x in range(5, 11):
		image.set_pixel(x, 12, color.darkened(0.18))
		image.set_pixel(x, 13, color.darkened(0.18))
	return ImageTexture.create_from_image(image)


func _render_leaderboard() -> void:
	_clear_content()
	var rows := _remote_ranking.duplicate(true)
	if rows.is_empty():
		var local_score := LocalPlayerData.solved_cases()
		if local_score > 0:
			rows.append(
				{
					"rank": 1,
					"userId": tr("PROFILE_DEFAULT_NAME"),
					"score": local_score,
					"solvedCases": local_score,
					"bestTime": "—",
					"local": true
				}
			)
	if rows.is_empty():
		_add_note(tr("PROFILE_NO_RANKING"))
		if not APIService.has_session():
			_add_note(tr("JOURNAL_OFFLINE_NOTE"))
		return
	var headings := [
		tr("JOURNAL_POSITION"),
		tr("PROFILE_PLAYER"),
		tr("PROFILE_CASES_SOLVED"),
		tr("PROFILE_BEST_TIME"),
		tr("JOURNAL_SCORE")
	]
	_add_table_row(headings, true, false)
	for index in rows.size():
		var entry: Variant = rows[index]
		if not entry is Dictionary:
			continue
		var rank := SafeText.integer(entry.get("rank"), index + 1)
		var user_id := SafeText.text(entry.get("username"), SafeText.text(entry.get("name"), ""))
		if user_id.is_empty():
			user_id = SafeText.text(entry.get("userId"), tr("PROFILE_DEFAULT_NAME"))
		var score := SafeText.display(entry.get("score"), "—")
		var solved := SafeText.display(entry.get("solvedCases"), "—")
		var best_time := SafeText.display(entry.get("bestTime"), "—")
		_add_table_row(
			["#%d" % rank, user_id, str(solved), str(best_time), str(score)],
			false,
			user_id == APIService.current_user_id or bool(entry.get("local", false)),
			rank
		)


func _render_history() -> void:
	_clear_content()
	var rows := _merged_history()
	if rows.is_empty():
		_add_note(tr("PROFILE_NO_STATS"))
		if not APIService.has_session():
			_add_note(tr("JOURNAL_OFFLINE_NOTE"))
		return
	_add_table_row(
		[
			tr("JOURNAL_CASE"),
			tr("JOURNAL_MODE"),
			tr("JOURNAL_RESULT"),
			tr("BOARD_TIME"),
			tr("JOURNAL_DATE")
		],
		true,
		false
	)
	for entry: Variant in rows:
		if not entry is Dictionary:
			continue
		var case_id := SafeText.text(entry.get("caseId"), "")
		var case_name := SafeText.text(
			entry.get("title"),
			SafeText.text(_case_titles.get(case_id), SafeText.text(case_id, tr("CASES_UNTITLED")))
		)
		var mode := _localized_mode(SafeText.text(entry.get("mode"), "classic"))
		var outcome := _localized_result(SafeText.text(entry.get("result"), ""))
		var time := _format_seconds(SafeText.integer(entry.get("timeSeconds"), -1))
		var timestamp := SafeText.integer(entry.get("timestamp"), 0)
		var date := _format_date(timestamp)
		var won := _won(entry)
		_add_table_row([case_name, mode, outcome, time, date], false, false, 0, won)


func _merged_history() -> Array:
	return _merge_history_entries(LocalPlayerData.history(), _remote_history)


func _merge_history_entries(local_entries: Array, remote_entries: Array) -> Array:
	var combined: Array = []
	var ids: Dictionary = {}
	for entry: Variant in local_entries:
		if not entry is Dictionary:
			continue
		var match_id := SafeText.text(entry.get("matchId"), "")
		if not match_id.is_empty() and ids.has(match_id):
			continue
		if not match_id.is_empty():
			ids[match_id] = combined.size()
		combined.append(entry.duplicate(true))
	var local_count := combined.size()
	var legacy_used: Dictionary = {}
	for entry: Variant in remote_entries:
		if not entry is Dictionary:
			continue
		var match_id := SafeText.text(entry.get("matchId"), "")
		var existing_index := int(ids.get(match_id, -1)) if not match_id.is_empty() else -1
		if existing_index < 0 and not match_id.is_empty():
			existing_index = _find_legacy_history_match(combined, local_count, entry, legacy_used)
		if existing_index >= 0:
			var existing: Dictionary = combined[existing_index]
			for key in ["matchId", "title", "timeSeconds"]:
				var missing := not existing.has(key) or existing[key] == null
				if not missing and key != "timeSeconds":
					missing = SafeText.text(existing[key], "").is_empty()
				if missing and entry.get(key) != null:
					existing[key] = entry[key]
			combined[existing_index] = existing
			if not match_id.is_empty():
				ids[match_id] = existing_index
				legacy_used[existing_index] = true
			continue
		if not match_id.is_empty():
			ids[match_id] = combined.size()
		combined.append(entry.duplicate(true))
	combined.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return SafeText.integer(a.get("timestamp"), 0) > SafeText.integer(b.get("timestamp"), 0)
	)
	return combined


func _find_legacy_history_match(
	entries: Array, local_count: int, remote: Dictionary, used: Dictionary
) -> int:
	var remote_case := SafeText.text(remote.get("caseId"), "")
	var remote_mode := SafeText.text(remote.get("mode"), "").to_upper()
	var remote_result := SafeText.text(remote.get("result"), "").to_upper()
	var remote_time := SafeText.integer(remote.get("timestamp"), 0)
	if remote_case.is_empty() or remote_mode.is_empty() or remote_result.is_empty() or remote_time <= 0:
		return -1
	var candidate := -1
	for index in local_count:
		var local: Dictionary = entries[index]
		if used.has(index) or not SafeText.text(local.get("matchId"), "").is_empty():
			continue
		if (
			SafeText.text(local.get("caseId"), "") != remote_case
			or SafeText.text(local.get("mode"), "").to_upper() != remote_mode
			or SafeText.text(local.get("result"), "").to_upper() != remote_result
			or abs(SafeText.integer(local.get("timestamp"), 0) - remote_time) > 15
		):
			continue
		if candidate >= 0:
			return -1
		candidate = index
	return candidate


func _add_table_row(
	values: Array, heading: bool, highlight: bool, rank: int = 0, won: bool = true
) -> void:
	var row_panel := _panel(MANILA if heading else Color("#EFE2C4") if highlight else PAPER, GOLD if rank > 0 and rank <= 3 else BORDER)
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row_panel)
	var grid := GridContainer.new()
	grid.columns = values.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	row_panel.add_child(grid)
	for index in values.size():
		var label_color := INK
		if not heading and values.size() == 5 and index == 2 and screen_type == "history":
			label_color = Color("#3D6B4F") if won else Color("#A63228")
		var label := _label(str(values[index]), 13 if not heading else 12, label_color)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x = 82 if index == 0 else 110
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if index == 0 and rank > 0 and rank <= 3:
			label.add_theme_color_override("font_color", GOLD)
		grid.add_child(label)


func _localized_mode(mode: String) -> String:
	match mode.to_lower():
		"tutorial":
			return tr("UI_TUTORIAL")
		"timed", "time_trial", "contrarreloj":
			return tr("CASES_MODE_TIMED")
		"versus":
			return tr("CASES_MODE_VERSUS")
		_:
			return tr("CASES_MODE_CLASSIC")


func _localized_result(result: String) -> String:
	return tr("JOURNAL_SOLVED") if result.to_upper() in ["WON", "SOLVED", "TRUE"] else tr("JOURNAL_FAILED")


func _won(entry: Dictionary) -> bool:
	var result := SafeText.text(entry.get("result"), "").to_upper()
	return bool(entry.get("won", false)) or result in ["WON", "SOLVED", "TRUE"]


func _format_seconds(seconds: int) -> String:
	if seconds < 0:
		return "—"
	return "%02d:%02d:%02d" % [int(seconds / 3600), int((seconds % 3600) / 60), seconds % 60]


func _format_date(timestamp: int) -> String:
	if timestamp <= 0:
		return "—"
	var date := Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [date.year, date.month, date.day]


func _add_note(text: String) -> void:
	var label := _label(text, 14, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _panel(background: Color, border_color: Color = BORDER) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel", PIXEL_UI_STYLE.flat_panel(background, 10.0, border_color, Vector2.ZERO)
	)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return panel


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(112, 36)
	button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(button)
	return button


func _clear_content() -> void:
	for child in _content.get_children():
		child.queue_free()
