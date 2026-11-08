extends Node

const GOLD := Color("#F39C12")
const CRIMSON := Color("#E74C3C")
const SURFACE := Color("#2A2A32")
const TEXT := Color("#F2F0EA")

var _active_toast: PanelContainer
var _toast_tween: Tween
var _toast_layer: CanvasLayer


func _ready() -> void:
	TranslationServer.set_locale("es")
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 100
	add_child(_toast_layer)
	APIService.api_error.connect(_on_api_error)
	APIService.offline_mode_changed.connect(_on_offline_mode_changed)


func show_toast(message: String, type: String = "info") -> void:
	var clean_message := clean_api_message(message) if type == "error" else message.strip_edges()
	if clean_message.is_empty():
		return
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	if is_instance_valid(_active_toast):
		_active_toast.queue_free()

	var style := StyleBoxFlat.new()
	style.bg_color = SURFACE
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = _toast_color(type)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 4)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12

	var toast := PanelContainer.new()
	_active_toast = toast
	toast.custom_minimum_size = Vector2(360, 56)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -180
	toast.offset_top = 24
	toast.offset_right = 180
	toast.offset_bottom = 80
	toast.add_theme_stylebox_override("panel", style)
	toast.modulate.a = 0.0
	var message_label := Label.new()
	message_label.text = "%s  %s" % [_toast_icon(type), clean_message]
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", TEXT)
	message_label.add_theme_font_size_override("font_size", 15)
	toast.add_child(message_label)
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
			"Tu sesión venció o no tienes permiso para realizar esta acción."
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
		"BAD_REQUEST":
			return "Revisa los datos ingresados e inténtalo de nuevo."
		"API_CASE_INVALID", "CASE_INVALID", "INVALID_CASE", "CASE_FORMAT_INVALID":
			return "El caso no se pudo cargar correctamente."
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
		or upper_message.contains("NO AUTORIZAD")
		or upper_message.contains("TU SESIÓN VENCIÓ")
	):
		player_message = "Tu sesión venció o no tienes permiso para realizar esta acción."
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
			return GOLD
		"error", "hint":
			return CRIMSON
		_:
			return Color("#85858F")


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
