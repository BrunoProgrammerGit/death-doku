extends Window

const GOLD := Color("#F39C12")
const PANEL := Color("#2A2A32")
const AVATAR_ROOT := "res://Imagenes/Personajes"
const AVATAR_EXTENSIONS := ["png", "jpg", "jpeg", "webp"]

var _username: LineEdit
var _email: LineEdit
var _password: LineEdit
var _avatar_section: VBoxContainer
var _avatar_grid: GridContainer
var _avatar_button_group: ButtonGroup
var _selected_avatar_path: String = ""
var _avatar_paths: Array[String] = []
var _title: Label
var _submit: Button
var _mode_toggle: Button
var _status: Label
var _register_mode: bool = false


func _ready() -> void:
	title = tr("AUTH_TITLE")
	size = Vector2i(500, 760)
	min_size = Vector2i(420, 640)
	exclusive = true
	_build_interface()
	APIService.auth_login_succeeded.connect(_on_login_succeeded)
	APIService.auth_registered.connect(_on_registered)
	APIService.api_error.connect(_on_api_error)


func _exit_tree() -> void:
	_disconnect_signal(APIService.auth_login_succeeded, _on_login_succeeded)
	_disconnect_signal(APIService.auth_registered, _on_registered)
	_disconnect_signal(APIService.api_error, _on_api_error)


func open_modal() -> void:
	_register_mode = false
	_update_mode()
	popup_centered()


func open_register_modal() -> void:
	_register_mode = true
	_update_mode()
	popup_centered()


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
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 12)
	margin.add_child(form)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 25)
	_title.add_theme_color_override("font_color", GOLD)
	form.add_child(_title)
	_username = _create_input_field(tr("AUTH_USERNAME"))
	form.add_child(_username)
	_email = _create_input_field(tr("PROFILE_EMAIL"))
	_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	form.add_child(_email)
	_password = _create_input_field(tr("PROFILE_PASSWORD"))
	_password.secret = true
	form.add_child(_password)
	_avatar_section = VBoxContainer.new()
	_avatar_section.add_theme_constant_override("separation", 8)
	form.add_child(_avatar_section)
	var avatar_label := Label.new()
	avatar_label.text = tr("AUTH_AVATAR_OPTIONAL")
	avatar_label.add_theme_color_override("font_color", Color("#F2F0EA"))
	_avatar_section.add_child(avatar_label)
	var avatar_scroll := ScrollContainer.new()
	avatar_scroll.custom_minimum_size = Vector2(0, 280)
	avatar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_avatar_section.add_child(avatar_scroll)
	_avatar_grid = GridContainer.new()
	_avatar_grid.columns = 4
	_avatar_grid.add_theme_constant_override("h_separation", 8)
	_avatar_grid.add_theme_constant_override("v_separation", 8)
	avatar_scroll.add_child(_avatar_grid)
	_avatar_button_group = ButtonGroup.new()
	_avatar_paths = _find_avatar_paths(AVATAR_ROOT)
	for index in range(_avatar_paths.size()):
		var texture := load(_avatar_paths[index]) as Texture2D
		if texture == null:
			push_warning("Could not load avatar portrait: %s" % _avatar_paths[index])
			continue
		var avatar_button := Button.new()
		avatar_button.custom_minimum_size = Vector2(64, 64)
		avatar_button.icon = texture
		avatar_button.icon_max_width = 52
		avatar_button.expand_icon = true
		avatar_button.tooltip_text = tr("AUTH_AVATAR_PREVIEW")
		avatar_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		avatar_button.toggle_mode = true
		avatar_button.button_group = _avatar_button_group
		avatar_button.add_theme_stylebox_override("normal", _avatar_button_style())
		avatar_button.add_theme_stylebox_override("hover", _avatar_button_style(true))
		avatar_button.add_theme_stylebox_override("pressed", _avatar_button_style(true, true))
		avatar_button.add_theme_stylebox_override("focus", _avatar_button_style(true))
		avatar_button.pressed.connect(_on_avatar_selected.bind(index))
		_avatar_grid.add_child(avatar_button)
	_submit = _button("")
	_submit.pressed.connect(_submit_form)
	form.add_child(_submit)
	_mode_toggle = _button("")
	_mode_toggle.pressed.connect(_toggle_mode)
	form.add_child(_mode_toggle)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(_status)
	_update_mode()


func _create_input_field(placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.custom_minimum_size.y = 46
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_color_override("font_color", Color("#F2F0EA"))
	field.add_theme_color_override("font_placeholder_color", Color("#92919A"))
	field.add_theme_stylebox_override("normal", _input_style())
	field.add_theme_stylebox_override("focus", _input_style(true))
	return field


func _button(button_text: String) -> Button:
	var button := Button.new()
	button.text = button_text
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override("font_color", Color("#F2F0EA"))
	button.add_theme_color_override("font_hover_color", GOLD)
	var normal := _button_style()
	var hover := _button_style(true)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	UIManager.bind_hover(button)
	return button


func _update_mode() -> void:
	if not is_node_ready():
		return
	_title.text = tr("AUTH_REGISTER_TITLE") if _register_mode else tr("AUTH_LOGIN_TITLE")
	_username.visible = _register_mode
	_avatar_section.visible = _register_mode
	_submit.text = tr("AUTH_REGISTER_ACTION") if _register_mode else tr("AUTH_LOGIN_ACTION")
	_mode_toggle.text = (
		tr("AUTH_SWITCH_TO_LOGIN") if _register_mode else tr("AUTH_SWITCH_TO_REGISTER")
	)
	_status.text = ""


func _toggle_mode() -> void:
	_register_mode = not _register_mode
	_update_mode()


func _submit_form() -> void:
	if _email.text.strip_edges().is_empty() or _password.text.is_empty():
		_status.text = tr("PROFILE_CREDENTIALS_REQUIRED")
		return
	_status.text = tr("AUTH_SENDING")
	_submit.disabled = true
	if _register_mode:
		if _username.text.strip_edges().is_empty():
			_status.text = tr("AUTH_USERNAME_REQUIRED")
			_submit.disabled = false
			return
		APIService.register_user(
			_username.text.strip_edges(),
			_email.text.strip_edges(),
			_password.text,
			_selected_avatar_path
		)
	else:
		APIService.login(_email.text.strip_edges(), _password.text)


func _on_login_succeeded(_user: Dictionary) -> void:
	_submit.disabled = false
	_password.clear()
	_status.text = tr("PROFILE_LOGIN_OK")
	hide()


func _on_registered(_user: Dictionary) -> void:
	_submit.disabled = false
	_password.clear()
	_register_mode = false
	_update_mode()
	_status.text = tr("AUTH_REGISTERED_SIGN_IN")


func _on_api_error(_status_code: int, message: String) -> void:
	_submit.disabled = false
	_status.text = message


func _on_avatar_selected(selected_index: int) -> void:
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


func _input_style(focused: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#202027")
	style.border_color = GOLD if focused else Color("#494951")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style


func _button_style(hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#383840") if hovered else PANEL
	style.border_color = GOLD if hovered else Color("#494951")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	return style


func _avatar_button_style(hovered: bool = false, selected: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#383840") if hovered else PANEL
	style.border_color = GOLD if hovered or selected else Color("#494951")
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style
