extends Node

const PIXEL_UI_STYLE = preload("res://scenes/board/PixelUiStyle.gd")
const PIXEL_ICON_SCRIPT = preload("res://scenes/board/PixelArtIcon.gd")
const LocalPlayerData = preload("res://scenes/user/LocalPlayerData.gd")
const OfflineDemoCase = preload("res://data/OfflineDemoCase.gd")
const AUDIO_SETTINGS_MODAL = preload("res://scenes/settings/AudioSettingsModal.gd")
const INK := Color("#222222")

var _active_toast: PanelContainer
var _toast_tween: Tween
var _toast_layer: CanvasLayer
var _service_layer: CanvasLayer
var _service_banner: PanelContainer
var _service_retry_button: Button
var _audio_settings_modal: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	TranslationServer.set_locale(LocalPlayerData.load_locale())
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 100
	add_child(_toast_layer)
	_service_layer = CanvasLayer.new()
	_service_layer.layer = 110
	add_child(_service_layer)
	APIService.api_error.connect(_on_api_error)
	APIService.offline_mode_changed.connect(_on_offline_mode_changed)
	APIService.backend_unavailable.connect(_on_backend_unavailable)
	APIService.backend_available.connect(_on_backend_available)
	APIService.versus_queue_state_changed.connect(_on_versus_queue_state_changed)


func open_audio_settings(pause_game: bool = false) -> void:
	if is_instance_valid(_audio_settings_modal):
		return
	var tree := get_tree()
	var previous_pause_state := tree.paused
	if pause_game:
		if not previous_pause_state and is_instance_valid(tree.current_scene):
			if tree.current_scene.has_method("_pause_for_audio_settings"):
				tree.current_scene.call("_pause_for_audio_settings")
		tree.paused = true
	_audio_settings_modal = AUDIO_SETTINGS_MODAL.new() as CanvasLayer
	_audio_settings_modal.configure_pause_state(previous_pause_state)
	_audio_settings_modal.closed.connect(_on_audio_settings_closed)
	add_child(_audio_settings_modal)


func _on_audio_settings_closed(previous_pause_state: bool) -> void:
	if is_instance_valid(_audio_settings_modal):
		_audio_settings_modal.queue_free()
	_audio_settings_modal = null
	if not previous_pause_state and is_instance_valid(get_tree().current_scene):
		if get_tree().current_scene.has_method("_resume_after_audio_settings"):
			get_tree().current_scene.call("_resume_after_audio_settings")
	get_tree().paused = previous_pause_state


func _on_versus_queue_state_changed(active: bool) -> void:
	if active:
		_on_backend_available()


func _on_backend_unavailable(_status_code: int) -> void:
	# The versus board already presents a waiting panel and retries matchmaking.
	# Do not cover that state with the global blocking service dialog.
	if APIService.versus_queue_active:
		return
	if not is_instance_valid(_service_banner):
		_build_service_banner()
	_service_banner.visible = true
	_service_retry_button.disabled = not APIService.can_retry_last_request()


func _on_backend_available() -> void:
	if is_instance_valid(_service_banner):
		_service_banner.queue_free()
	_service_banner = null
	_service_retry_button = null


func _build_service_banner() -> void:
	var panel := PanelContainer.new()
	_service_banner = panel
	panel.name = "ServiceStatusBanner"
	panel.custom_minimum_size = Vector2(620, 138)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -310
	panel.offset_top = 18
	panel.offset_right = 310
	panel.offset_bottom = 156
	var panel_style := PIXEL_UI_STYLE.flat_panel(
		Color("#FAF6EC"), 8.0, Color("#C93B2B")
	)
	panel_style.set_border_width_all(2)
	panel_style.anti_aliasing = false
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_service_layer.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	content.add_child(heading)
	var warning := PIXEL_ICON_SCRIPT.new() as DeathDokuPixelArtIcon
	warning.kind = "warning"
	warning.custom_minimum_size = Vector2(24, 24)
	heading.add_child(warning)
	var title := Label.new()
	title.text = tr("SERVICE_DOWN_TITLE")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#1E1815"))
	heading.add_child(title)
	var explanation := Label.new()
	explanation.text = tr("SERVICE_DOWN_BODY")
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.add_theme_color_override("font_color", Color("#1E1815"))
	content.add_child(explanation)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	_service_retry_button = Button.new()
	_service_retry_button.text = tr("SERVICE_RETRY")
	_service_retry_button.custom_minimum_size = Vector2(132, 34)
	_service_retry_button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(_service_retry_button, true)
	_service_retry_button.disabled = not APIService.can_retry_last_request()
	_service_retry_button.pressed.connect(_on_service_retry_pressed)
	actions.add_child(_service_retry_button)
	var tutorial_button := Button.new()
	tutorial_button.text = tr("SERVICE_TUTORIAL")
	tutorial_button.custom_minimum_size = Vector2(152, 34)
	tutorial_button.add_theme_font_size_override("font_size", 13)
	PIXEL_UI_STYLE.style_button(tutorial_button)
	tutorial_button.pressed.connect(_start_tutorial)
	actions.add_child(tutorial_button)


func _on_service_retry_pressed() -> void:
	if APIService.retry_last_request():
		_service_retry_button.disabled = true
		_service_retry_button.text = tr("SERVICE_RETRYING")


func _start_tutorial() -> void:
	var demo_case := OfflineDemoCase.load_document()
	if demo_case.is_empty():
		push_error("The tutorial case could not be loaded.")
		return
	AudioManager.play_effect("case_start")
	demo_case["offlineDemo"] = true
	demo_case["localTutorial"] = true
	demo_case["is_tutorial_mode"] = true
	APIService.selected_mode = "classic"
	APIService.selected_case = demo_case
	var change_error := get_tree().change_scene_to_file("res://scenes/board/GameBoard.tscn")
	if change_error != OK:
		push_error("Could not open the tutorial scene: %s" % error_string(change_error))


func show_toast(message: String, type: String = "info") -> void:
	var clean_message := clean_api_message(message) if type == "error" else message.strip_edges()
	if clean_message.is_empty():
		return
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	if is_instance_valid(_active_toast):
		_active_toast.queue_free()

	var toast := PanelContainer.new()
	_active_toast = toast
	toast.custom_minimum_size = Vector2(400, 64)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -200
	toast.offset_top = 24
	toast.offset_right = 200
	toast.offset_bottom = 88
	toast.add_theme_stylebox_override("panel", PIXEL_UI_STYLE.paper_panel(12.0))
	toast.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toast.modulate.a = 0.0
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	toast.add_child(content)
	var icon := Label.new()
	icon.text = _toast_icon(type)
	icon.add_theme_color_override("font_color", _toast_color(type))
	icon.add_theme_font_size_override("font_size", 18)
	content.add_child(icon)
	var message_label := Label.new()
	message_label.text = clean_message
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", INK)
	message_label.add_theme_font_size_override("font_size", 15)
	content.add_child(message_label)
	_toast_layer.add_child(toast)

	_toast_tween = create_tween()
	_toast_tween.tween_property(toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(toast.queue_free)


func clean_api_message(raw_message: String) -> String:
	var normalized := raw_message.strip_edges()
	var known_messages := PackedStringArray(
		[
			"No encontramos ninguna cuenta registrada con este correo.",
			"El correo o la contraseña son incorrectos. Inténtalo de nuevo.",
			"Revisa los datos ingresados e inténtalo de nuevo.",
			"El caso no se pudo cargar correctamente.",
			"No pudimos conectar con el servidor. Revisa tu conexión a internet.",
			"Sin conexión al servidor. Puedes continuar explorando los casos de demostración.",
			"No pudimos completar la solicitud. Inténtalo de nuevo.",
			"Esta función necesita conexión con el servidor.",
			"Tu sesión venció o no tienes permiso para realizar esta acción.",
			"Inicia sesión para consultar los expedientes. Tu sesión pudo haber vencido.",
			"Tu cuenta no tiene permiso para realizar esta acción.",
			"El servicio tuvo un problema temporal. Inténtalo de nuevo en unos momentos.",
			"El servicio respondió con datos inesperados. Inténtalo de nuevo."
		]
	)
	if normalized in known_messages:
		return normalized
	var code := normalized.to_upper().replace("-", "_").replace(" ", "_")
	var upper_message := normalized.to_upper()
	var player_message := _message_for_api_code(code)
	if player_message.is_empty():
		player_message = _message_for_api_pattern(upper_message)
	if player_message.is_empty():
		player_message = "No pudimos completar la solicitud. Inténtalo de nuevo."
	return player_message


func _message_for_api_code(code: String) -> String:
	match code:
		"USER_NOT_FOUND":
			return "No encontramos ninguna cuenta registrada con este correo."
		"INVALID_CREDENTIALS", "BAD_CREDENTIALS":
			return "El correo o la contraseña son incorrectos. Inténtalo de nuevo."
		"UNAUTHENTICATED", "SESSION_REQUIRED", "FALTA_UN_BEARER_TOKEN_VÁLIDO":
			return "Inicia sesión para consultar los expedientes. Tu sesión pudo haber vencido."
		"BAD_REQUEST":
			return "Revisa los datos ingresados e inténtalo de nuevo."
		"API_CASE_INVALID", "CASE_INVALID", "INVALID_CASE", "CASE_FORMAT_INVALID":
			return "El caso no se pudo cargar correctamente."
		"FORBIDDEN":
			return "Tu cuenta no tiene permiso para realizar esta acción."
		"SERVER_ERROR", "INTERNAL_SERVER_ERROR", "UPSTREAM_UNAVAILABLE", "SERVICE_UNAVAILABLE":
			return "El servicio tuvo un problema temporal. Inténtalo de nuevo en unos momentos."
		"INVALID_RESPONSE":
			return "El servicio respondió con datos inesperados. Inténtalo de nuevo."
	return ""


func _message_for_api_pattern(upper_message: String) -> String:
	var player_message := ""
	if (
		upper_message.contains("CONNECTION")
		or upper_message.contains("NETWORK")
		or upper_message.contains("TIMEOUT")
		or upper_message.contains("UNREACHABLE")
		or upper_message.contains("CONEXI")
		or upper_message.contains("HTTPREQUEST")
		or upper_message.contains("FAILED TO FETCH")
		or upper_message.contains("FETCH FAILED")
	):
		player_message = "No pudimos conectar con el servidor. Revisa tu conexión a internet."
	elif (
		(upper_message.contains("CASE") or upper_message.contains("CASO"))
		and (
			upper_message.contains("INVALID")
			or upper_message.contains("FORMAT")
			or upper_message.contains("JSON")
			or upper_message.contains("INVÁLID")
			or upper_message.contains("INVALID")
		)
	):
		player_message = "El caso no se pudo cargar correctamente."
	elif (
		upper_message.contains("INVALID_CREDENTIALS")
		or upper_message.contains("BAD_CREDENTIALS")
		or upper_message.contains("INVALID CREDENTIALS")
		or upper_message.contains("CREDENCIALES")
		or upper_message.contains("LA CONTRASEÑA SON INCORRECTOS")
	):
		player_message = "El correo o la contraseña son incorrectos. Inténtalo de nuevo."
	elif (
		upper_message.contains("USER_NOT_FOUND")
		or upper_message.contains("USER NOT FOUND")
		or upper_message.contains("USUARIO NO ENCONTRADO")
	):
		player_message = "No encontramos ninguna cuenta registrada con este correo."
	elif (
		upper_message.contains("UNAUTHORIZED")
		or upper_message.contains("UNAUTHENTICATED")
		or upper_message.contains("FALTA UN BEARER TOKEN")
		or upper_message.contains("SESSION_REQUIRED")
		or upper_message.contains("NO AUTORIZAD")
		or upper_message.contains("TU SESIÓN VENCIÓ")
	):
		player_message = "Inicia sesión para consultar los expedientes. Tu sesión pudo haber vencido."
	elif upper_message.contains("FORBIDDEN") or upper_message.contains("NO TIENES PERMISO"):
		player_message = "Tu cuenta no tiene permiso para realizar esta acción."
	elif (
		upper_message.contains("SERVER_ERROR")
		or upper_message.contains("INTERNAL_SERVER_ERROR")
		or upper_message.contains("UPSTREAM_UNAVAILABLE")
		or upper_message.contains("SERVICE_UNAVAILABLE")
		or upper_message.contains("SERVICE UNAVAILABLE")
		or upper_message.contains("GATEWAY TIMEOUT")
		or upper_message.contains("HTTP_5")
	):
		player_message = "El servicio tuvo un problema temporal. Inténtalo de nuevo en unos momentos."
	elif upper_message.contains("INVALID_RESPONSE"):
		player_message = "El servicio respondió con datos inesperados. Inténtalo de nuevo."
	elif upper_message.contains("LA SOLICITUD NO ES VÁLIDA"):
		player_message = "Revisa los datos ingresados e inténtalo de nuevo."
	return player_message


func _on_api_error(_status_code: int, message: String) -> void:
	show_toast(message, "error")


func _on_offline_mode_changed(enabled: bool) -> void:
	if enabled:
		show_toast(
			"Sin conexión al servidor. Puedes continuar explorando los casos de demostración.",
			"info"
		)


func _toast_color(type: String) -> Color:
	match type:
		"success":
			return Color("#557D4A")
		"error", "hint":
			return Color("#A34D43")
		_:
			return Color("#8A6B3B")


func _toast_icon(type: String) -> String:
	match type:
		"success":
			return "✓"
		"error":
			return "!"
		"hint":
			return "✦"
		_:
			return "i"


func bind_hover(control: Control) -> void:
	control.resized.connect(_update_pivot.bind(control))
	_update_pivot(control)
	control.mouse_entered.connect(_animate_hover.bind(control, true))
	control.mouse_exited.connect(_animate_hover.bind(control, false))


func _update_pivot(control: Control) -> void:
	if is_instance_valid(control):
		control.pivot_offset = control.size / 2.0


func _animate_hover(control: Control, hovered: bool) -> void:
	if not is_instance_valid(control):
		return
	var target_scale := Vector2(1.05, 1.05) if hovered else Vector2.ONE
	var target_modulate := Color(1.12, 1.12, 1.12, 1.0) if hovered else Color.WHITE
	var tween := create_tween().set_parallel(true)
	tween.tween_property(control, "scale", target_scale, 0.14).set_trans(Tween.TRANS_SINE)
	tween.tween_property(control, "modulate", target_modulate, 0.14).set_trans(Tween.TRANS_SINE)
