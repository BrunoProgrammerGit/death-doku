extends Window

## Keycloak device authorization grant (RFC 8628).
##
## The client never handles passwords: the player opens the verification page
## in the browser, enters the user_code and approves the session there.
## Only the user_code and the verification URIs are displayed; the device_code
## and the tokens stay inside APIService, in memory.

const MUTED := Color("#6E6259")
const INK := Color("#1E1815")
const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const SafeText := preload("res://core/SafeText.gd")
const AVATAR_ROOT := "res://Imagenes/Personajes"
const AVATAR_EXTENSIONS := ["png", "jpg", "jpeg", "webp"]
const DEFAULT_AVATAR_PATH := "res://assets/characters/default_character.svg"
const PROFILE_NAME_MAX_LENGTH := 100

enum State { INITIAL, WAITING, ERROR, PROFILE, SUCCESS }

var _title: Label
var _hint: Label
var _start_button: Button
var _initial_box: VBoxContainer
var _waiting_box: VBoxContainer
var _waiting_detail: VBoxContainer
var _error_box: VBoxContainer
var _avatar_box: VBoxContainer
var _success_box: VBoxContainer
var _user_code_label: Label
var _url_label: Label
var _status: Label
var _error_message: Label
var _avatar_status: Label
var _avatar_save: Button
var _avatar_grid: GridContainer
var _avatar_button_group: ButtonGroup
var _avatar_buttons_by_path: Dictionary = {}
var _name_input: LineEdit
var _selected_avatar_path: String = ""
var _avatar_paths: Array[String] = []
var _register_mode: bool = false
var _state: int = State.INITIAL
var _user_code: String = ""
var _verification_uri: String = ""
var _verification_uri_complete: String = ""


func _ready() -> void:
	# This Window is pre-instantiated by multiple screens. Keep it closed until
	# the player explicitly chooses Sign in or Register.
	hide()
	title = tr("AUTH_TITLE")
	size = Vector2i(500, 600)
	min_size = Vector2i(420, 480)
	exclusive = true
	_build_interface()
	APIService.auth_login_succeeded.connect(_on_login_succeeded)
	APIService.auth_registered.connect(_on_registered)
	APIService.api_error.connect(_on_api_error)
	APIService.device_auth_code_ready.connect(_on_device_code_ready)
	APIService.device_auth_notice.connect(_on_device_notice)
	APIService.device_auth_failed.connect(_on_device_failed)
	close_requested.connect(_on_close_requested)
	visibility_changed.connect(_on_visibility_changed)


func _exit_tree() -> void:
	_disconnect_signal(APIService.auth_login_succeeded, _on_login_succeeded)
	_disconnect_signal(APIService.auth_registered, _on_registered)
	_disconnect_signal(APIService.api_error, _on_api_error)
	_disconnect_signal(APIService.device_auth_code_ready, _on_device_code_ready)
	_disconnect_signal(APIService.device_auth_notice, _on_device_notice)
	_disconnect_signal(APIService.device_auth_failed, _on_device_failed)


# --- Entry points used by the screens ----------------------------------------


func open_modal() -> void:
	_register_mode = false
	_prepare_initial()
	_popup()


func open_register_modal() -> void:
	_register_mode = true
	_prepare_initial()
	_popup()
	_start_flow()


# --- Interface ---------------------------------------------------------------


func _build_interface() -> void:
	var content_root := Control.new()
	content_root.name = "PixelUiContent"
	content_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	PIXEL_UI_STYLE.apply_theme(content_root)
	PIXEL_UI_STYLE.add_background(content_root, 0.62)
	add_child(content_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	content_root.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var intro_panel := PanelContainer.new()
	intro_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(12.0))
	intro_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(intro_panel)
	var intro_content := VBoxContainer.new()
	intro_content.add_theme_constant_override("separation", 6)
	intro_panel.add_child(intro_content)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", INK)
	intro_content.add_child(_title)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override("font_color", INK)
	intro_content.add_child(_hint)

	_initial_box = _state_box(root)
	_start_button = _button(tr("AUTH_DEVICE_START"))
	_start_button.pressed.connect(_start_flow)
	_initial_box.add_child(_start_button)
	_initial_box.add_child(_cancel_button())

	_waiting_box = _state_box(root)
	_waiting_detail = VBoxContainer.new()
	_waiting_detail.add_theme_constant_override("separation", 10)
	_waiting_box.add_child(_waiting_detail)
	var code_caption := Label.new()
	code_caption.text = tr("AUTH_DEVICE_CODE_LABEL")
	code_caption.add_theme_color_override("font_color", MUTED)
	_waiting_detail.add_child(code_caption)
	_user_code_label = Label.new()
	_user_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_user_code_label.add_theme_font_size_override("font_size", 44)
	_user_code_label.add_theme_color_override("font_color", INK)
	_waiting_detail.add_child(_user_code_label)
	var url_caption := Label.new()
	url_caption.text = tr("AUTH_DEVICE_URL_LABEL")
	url_caption.add_theme_color_override("font_color", MUTED)
	_waiting_detail.add_child(url_caption)
	_url_label = Label.new()
	_url_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_url_label.add_theme_color_override("font_color", INK)
	_waiting_detail.add_child(_url_label)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 8)
	_waiting_detail.add_child(actions)
	var open_browser := _button(tr("AUTH_DEVICE_OPEN"))
	open_browser.pressed.connect(_open_browser)
	actions.add_child(open_browser)
	var copy_code := _button(tr("AUTH_DEVICE_COPY"))
	copy_code.pressed.connect(_copy_code)
	actions.add_child(copy_code)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_waiting_box.add_child(_status)
	_waiting_box.add_child(_cancel_button())

	_error_box = _state_box(root)
	_error_message = Label.new()
	_error_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_message.add_theme_color_override("font_color", Color("#9C4640"))
	_error_box.add_child(_error_message)
	var retry := _button(tr("AUTH_DEVICE_RETRY"))
	retry.pressed.connect(_start_flow)
	_error_box.add_child(retry)
	_error_box.add_child(_cancel_button())

	_avatar_box = _state_box(root)
	var name_caption := Label.new()
	name_caption.text = tr("AUTH_PROFILE_NAME_LABEL")
	name_caption.add_theme_color_override("font_color", INK)
	_avatar_box.add_child(name_caption)
	_name_input = LineEdit.new()
	_name_input.max_length = PROFILE_NAME_MAX_LENGTH
	_name_input.placeholder_text = tr("AUTH_PROFILE_NAME_PLACEHOLDER")
	_avatar_box.add_child(_name_input)
	var avatar_caption := Label.new()
	avatar_caption.text = tr("AUTH_PROFILE_AVATAR_LABEL")
	avatar_caption.add_theme_color_override("font_color", INK)
	_avatar_box.add_child(avatar_caption)
	var avatar_scroll := ScrollContainer.new()
	avatar_scroll.custom_minimum_size = Vector2(0, 220)
	avatar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	avatar_scroll.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_avatar_box.add_child(avatar_scroll)
	_avatar_grid = GridContainer.new()
	_avatar_grid.columns = 4
	_avatar_grid.add_theme_constant_override("h_separation", 8)
	_avatar_grid.add_theme_constant_override("v_separation", 8)
	avatar_scroll.add_child(_avatar_grid)
	_avatar_button_group = ButtonGroup.new()
	_build_avatar_grid()
	_avatar_status = Label.new()
	_avatar_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_avatar_box.add_child(_avatar_status)
	_avatar_save = _button(tr("AUTH_AVATAR_SAVE"))
	_avatar_save.pressed.connect(_save_profile)
	_avatar_box.add_child(_avatar_save)

	_success_box = _state_box(root)
	var success_label := Label.new()
	success_label.text = tr("PROFILE_LOGIN_OK")
	success_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	success_label.add_theme_color_override("font_color", INK)
	_success_box.add_child(success_label)
	var continue_button := _button(tr("AUTH_DEVICE_CONTINUE"))
	continue_button.pressed.connect(_finish_success)
	_success_box.add_child(continue_button)

	_set_state(State.INITIAL)


func _state_box(parent: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(14.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(box)
	parent.add_child(panel)
	return box


func _show_state_box(box: VBoxContainer, visible_state: bool) -> void:
	box.visible = visible_state
	box.get_parent().visible = visible_state


func _cancel_button() -> Button:
	var button := _button(tr("AUTH_DEVICE_CANCEL"))
	button.pressed.connect(_cancel)
	return button


func _button(button_text: String) -> Button:
	var button := Button.new()
	button.text = button_text
	var text_width := PIXEL_UI_STYLE.ui_theme().default_font.get_string_size(button_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var button_width := minf(300.0, maxf(110.0, text_width + 28.0))
	button.custom_minimum_size = Vector2(button_width, 34)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(button)
	UIManager.bind_hover(button)
	return button


# --- Flow --------------------------------------------------------------------


func _prepare_initial() -> void:
	APIService.cancel_device_login()
	_user_code = ""
	_verification_uri = ""
	_verification_uri_complete = ""
	_selected_avatar_path = ""
	if is_instance_valid(_name_input):
		_name_input.text = ""
	_clear_avatar_selection()
	_avatar_status.text = ""
	_avatar_save.disabled = false
	_set_state(State.INITIAL)


func _popup() -> void:
	popup_centered()
	if is_instance_valid(_start_button):
		_start_button.grab_focus()


func _start_flow() -> void:
	APIService.cancel_device_login()
	_selected_avatar_path = ""
	if is_instance_valid(_name_input):
		_name_input.text = ""
	_clear_avatar_selection()
	_avatar_status.text = ""
	_avatar_save.disabled = false
	_set_state(State.WAITING)
	_waiting_detail.visible = false
	_status.text = tr("AUTH_DEVICE_CONNECTING")
	APIService.start_device_login()


func _set_state(state: int) -> void:
	_state = state
	_title.text = tr("AUTH_REGISTER_TITLE") if _register_mode else tr("AUTH_LOGIN_TITLE")
	if state == State.PROFILE:
		_title.text = tr("AUTH_PROFILE_TITLE")
	var shows_instruction := (
		state == State.INITIAL
		or state == State.WAITING
		or state == State.ERROR
		or state == State.PROFILE
	)
	_hint.visible = shows_instruction
	if state == State.WAITING:
		_hint.text = tr("AUTH_DEVICE_WAITING_HINT")
	elif state == State.PROFILE:
		_hint.text = tr("AUTH_PROFILE_HINT")
	elif state == State.INITIAL or state == State.ERROR:
		_hint.text = (
			tr("AUTH_DEVICE_REGISTER_HINT") if _register_mode else tr("AUTH_DEVICE_INITIAL_HINT")
		)
	_show_state_box(_initial_box, state == State.INITIAL)
	_show_state_box(_waiting_box, state == State.WAITING)
	_show_state_box(_error_box, state == State.ERROR)
	_show_state_box(_avatar_box, state == State.PROFILE)
	_show_state_box(_success_box, state == State.SUCCESS)


func _on_device_code_ready(code: Dictionary) -> void:
	if _state != State.WAITING:
		return
	_user_code = SafeText.text(code.get("user_code"), "")
	_verification_uri = SafeText.text(code.get("verification_uri"), "")
	_verification_uri_complete = SafeText.text(code.get("verification_uri_complete"), "")
	_user_code_label.text = _user_code
	_url_label.text = _verification_uri
	_waiting_detail.visible = true
	_status.text = tr("AUTH_DEVICE_WAITING")


func _on_device_notice(code: String) -> void:
	if _state != State.WAITING:
		return
	match code:
		"slow_down":
			_status.text = tr("AUTH_DEVICE_SLOW_DOWN")
		_:
			_status.text = tr("AUTH_DEVICE_WAITING")


func _on_device_failed(code: String) -> void:
	if _state != State.WAITING:
		return
	_error_message.text = _failure_text(code)
	_set_state(State.ERROR)


func _on_login_succeeded(user: Dictionary) -> void:
	if _state != State.WAITING:
		return
	var display_name := SafeText.text(user.get("name"), "")
	var avatar := SafeText.text(user.get("avatar"), "")
	if display_name.is_empty() or avatar.is_empty():
		_show_profile_step(display_name, avatar)
		return
	_set_state(State.SUCCESS)


func _show_profile_step(display_name: String, avatar: String) -> void:
	_set_state(State.PROFILE)
	if is_instance_valid(_name_input):
		_name_input.text = display_name
		_name_input.grab_focus()
	_avatar_status.text = ""
	_avatar_save.disabled = false
	_preselect_avatar(avatar)


func _save_profile() -> void:
	if not is_instance_valid(_name_input):
		return
	var safe_name := _name_input.text.strip_edges()
	if safe_name.is_empty():
		_avatar_status.text = tr("AUTH_PROFILE_NAME_REQUIRED")
		_name_input.grab_focus()
		return
	if safe_name.length() > PROFILE_NAME_MAX_LENGTH:
		_avatar_status.text = tr("AUTH_PROFILE_NAME_TOO_LONG")
		_name_input.grab_focus()
		return
	var avatar := _selected_avatar_path
	if avatar.is_empty():
		avatar = DEFAULT_AVATAR_PATH
	_avatar_save.disabled = true
	_avatar_status.text = tr("AUTH_SENDING")
	APIService.update_profile(safe_name, avatar)


func _on_registered(_user: Dictionary) -> void:
	if _state != State.PROFILE:
		return
	_avatar_save.disabled = false
	_set_state(State.SUCCESS)


func _on_api_error(_status_code: int, message: String) -> void:
	if _state != State.PROFILE:
		return
	_avatar_save.disabled = false
	if message.strip_edges() == "NOT_IMPLEMENTED":
		return
	_avatar_status.text = UIManager.clean_api_message(message)


func _failure_text(code: String) -> String:
	match code:
		"expired_token":
			return tr("AUTH_DEVICE_EXPIRED")
		"access_denied":
			return tr("AUTH_DEVICE_DENIED")
		"connection_error":
			return tr("AUTH_DEVICE_CONNECTION")
		"not_configured":
			return tr("AUTH_DEVICE_NOT_CONFIGURED")
		"unsafe_url":
			return (
				tr("AUTH_DEVICE_URL_INVALID")
				+ "\n"
				+ tr("AUTH_DEVICE_MANUAL_HINT")
			)
		"server_error":
			return tr("AUTH_DEVICE_SERVER_ERROR")
	return tr("AUTH_DEVICE_INVALID")


func _cancel() -> void:
	APIService.cancel_device_login()
	hide()
	_set_state(State.INITIAL)


func _finish_success() -> void:
	hide()
	_set_state(State.INITIAL)


func _on_close_requested() -> void:
	_cancel()


func _on_visibility_changed() -> void:
	if not visible and APIService.is_device_login_active():
		APIService.cancel_device_login()


# --- Browser and clipboard ---------------------------------------------------


func _open_browser() -> void:
	var target := _verification_uri_complete
	if target.is_empty() or not AppConfig.is_allowed_verification_url(target):
		target = _verification_uri
	if not AppConfig.is_allowed_verification_url(target):
		_status.text = (
			tr("AUTH_DEVICE_URL_INVALID")
			+ "\n"
			+ tr("AUTH_DEVICE_MANUAL_HINT")
		)
		return
	var error := OS.shell_open(target)
	if error != OK:
		_status.text = (
			tr("AUTH_DEVICE_OPEN_FAILED")
			+ "\n"
			+ tr("AUTH_DEVICE_MANUAL_HINT")
		)


func _copy_code() -> void:
	if _user_code.is_empty():
		return
	DisplayServer.clipboard_set(_user_code)
	_status.text = tr("AUTH_DEVICE_COPIED")


# --- Avatar ------------------------------------------------------------------


func _build_avatar_grid() -> void:
	_avatar_paths = _find_avatar_paths(AVATAR_ROOT)
	for index in range(_avatar_paths.size()):
		var texture := load(_avatar_paths[index]) as Texture2D
		if texture == null:
			push_warning("Could not load avatar portrait: %s" % _avatar_paths[index])
			continue
		var avatar_button := Button.new()
		avatar_button.custom_minimum_size = Vector2(64, 64)
		avatar_button.icon = texture
		avatar_button.expand_icon = true
		avatar_button.tooltip_text = tr("AUTH_AVATAR_PREVIEW")
		avatar_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		avatar_button.toggle_mode = true
		avatar_button.button_group = _avatar_button_group
		avatar_button.add_theme_color_override("font_color", INK)
		avatar_button.add_theme_color_override("font_hover_color", INK)
		avatar_button.add_theme_color_override("font_pressed_color", INK)
		avatar_button.add_theme_color_override("font_hover_pressed_color", INK)
		avatar_button.add_theme_color_override("font_focus_color", INK)
		avatar_button.add_theme_color_override("font_disabled_color", MUTED)
		avatar_button.add_theme_stylebox_override("normal", _avatar_button_style())
		avatar_button.add_theme_stylebox_override("hover", _avatar_button_style(true))
		avatar_button.add_theme_stylebox_override("pressed", _avatar_button_style(true, true))
		avatar_button.add_theme_stylebox_override("focus", _avatar_button_style(true))
		avatar_button.pressed.connect(_on_avatar_selected.bind(index))
		_avatar_grid.add_child(avatar_button)
		_avatar_buttons_by_path[_avatar_paths[index]] = avatar_button


func _preselect_avatar(avatar: String) -> void:
	_selected_avatar_path = avatar if _is_usable_avatar(avatar) else ""
	if _selected_avatar_path.is_empty():
		return
	var selected_button := _avatar_buttons_by_path.get(_selected_avatar_path) as Button
	if selected_button != null:
		selected_button.button_pressed = true


func _clear_avatar_selection() -> void:
	_avatar_button_group.allow_unpress = true
	for button: Variant in _avatar_buttons_by_path.values():
		var avatar_button := button as Button
		if avatar_button != null:
			avatar_button.button_pressed = false


func _is_usable_avatar(path: String) -> bool:
	return (
		not path.is_empty()
		and (
			path.begins_with("res://assets/characters/")
			or path.begins_with("res://Imagenes/Personajes/")
		)
		and not path.contains("..")
		and ResourceLoader.exists(path)
	)


func _on_avatar_selected(selected_index: int) -> void:
	if selected_index < 0 or selected_index >= _avatar_paths.size():
		return
	_selected_avatar_path = _avatar_paths[selected_index]


func _find_avatar_paths(directory_path: String) -> Array[String]:
	var paths: Array[String] = []
	for entry in ResourceLoader.list_directory(directory_path):
		var entry_path := directory_path.path_join(entry)
		if entry.ends_with("/"):
			paths.append_array(_find_avatar_paths(entry_path.trim_suffix("/")))
		elif entry.get_extension().to_lower() in AVATAR_EXTENSIONS:
			if ResourceLoader.exists(entry_path):
				paths.append(entry_path)
			else:
				push_warning("Avatar image is not imported as a Godot resource: %s" % entry_path)
	paths.sort()
	return paths


func _disconnect_signal(source: Signal, callback: Callable) -> void:
	if source.is_connected(callback):
		source.disconnect(callback)


# --- Styles ------------------------------------------------------------------


func _avatar_button_style(hovered: bool = false, selected: bool = false) -> StyleBoxTexture:
	var style := PIXEL_UI_STYLE.wood_frame(4.0)
	style.modulate_color = Color("#F4D898") if selected else Color("#FFF0CF") if hovered else Color.WHITE
	return style
