extends Node

## DeathDoku API client.
##
## M2 scope: HTTP core + session + load_current_user().
## Every other endpoint stays as a NOT_IMPLEMENTED stub until its milestone.
##
## Session rules:
## - Tokens live only in memory, never on disk and never in logs.
## - A 401 triggers at most ONE refresh (single flight) and one retry.
## - A failed refresh clears the session and the endpoint reports UNAUTHORIZED.
## - Transport errors switch offline_mode on; a later success switches it off.
##
## The client never sends X-User-Id or X-Gateway-Secret: the gateway injects
## them after validating the bearer token.

signal api_error(status_code: int, message: String)
signal offline_mode_changed(enabled: bool)

signal auth_login_succeeded(user: Dictionary)
signal auth_registered(user: Dictionary)

signal case_library_loaded(case_summaries: Array)
signal case_loaded(case_data: Dictionary)
signal case_validated(result: Dictionary)
signal case_hint_received(hint: Dictionary)

signal timed_match_created(match_data: Dictionary)
signal timed_match_finished(result: Dictionary)

signal versus_matches_loaded(matches: Array)
signal versus_match_created(match_data: Dictionary)
signal versus_match_joined(match_data: Dictionary)
signal versus_progress_received(progress: Dictionary)
signal versus_result_received(result: Dictionary)

signal profile_loaded(profile: Dictionary)
signal profile_stats_loaded(stats: Dictionary)
signal achievements_loaded(achievements: Array)
signal ranking_loaded(entries: Array)

## Emitted when an in-flight refresh finishes. Private to the client: screens
## must not depend on it.
signal _refresh_finished(success: bool)

const ERROR_KEYS: Array[String] = ["error", "message", "detail"]
const MAX_ERROR_LENGTH := 300

var access_token: String = ""
var current_user_id: String = ""
var offline_mode: bool = false
var selected_case: Dictionary = {}
var selected_mode: String = "classic"

## Duration of the last completed request, in milliseconds. Useful for
## diagnostics; it carries no payload data.
var last_request_ms: int = 0

var _refresh_token: String = ""
var _access_expires_at: float = 0.0
var _client_id: String = ""
var _refreshing: bool = false


func _ready() -> void:
	_adopt_dev_session()


# --- Session -----------------------------------------------------------------


func has_session() -> bool:
	return not access_token.is_empty()


func clear_session() -> void:
	access_token = ""
	_refresh_token = ""
	_access_expires_at = 0.0
	_client_id = ""
	current_user_id = ""


## Development shortcut: only an editor build (F5 from the Godot editor)
## adopts the tokens exported by infra/keycloak/dev_token.ps1. Exported builds,
## debug or release, never read them.
func _adopt_dev_session() -> void:
	if not OS.has_feature("editor"):
		return
	var token := OS.get_environment("DEATHDOKU_DEV_TOKEN").strip_edges()
	if token.is_empty():
		return
	var refresh_token := OS.get_environment("DEATHDOKU_DEV_REFRESH_TOKEN").strip_edges()
	var expires_raw := OS.get_environment("DEATHDOKU_DEV_TOKEN_EXPIRES_AT").strip_edges()
	var client_id := OS.get_environment("DEATHDOKU_CLIENT_ID").strip_edges()
	access_token = token
	_refresh_token = refresh_token
	_access_expires_at = expires_raw.to_float() if expires_raw.is_valid_float() else 0.0
	_client_id = client_id if not client_id.is_empty() else AppConfig.client_id()


# --- Users -------------------------------------------------------------------


func load_current_user() -> void:
	_load_current_user_async()


func _load_current_user_async() -> void:
	if access_token.is_empty():
		api_error.emit(401, "SESSION_REQUIRED")
		return
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/usuarios/users/me", {}, null, "error"
	)
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
		return
	var status := int(result.get("status", 0))
	if status == 401:
		api_error.emit(401, "UNAUTHORIZED")
		return
	if status < 200 or status >= 300:
		api_error.emit(status, str(result.get("message", _stable_code(status))))
		return
	var data: Variant = result.get("data", {})
	var profile: Dictionary = data if data is Dictionary else {}
	var user_id := str(profile.get("userId", "")).strip_edges()
	if not user_id.is_empty():
		current_user_id = user_id
	profile_loaded.emit(profile)


# --- Cases, matches, profile statistics (later milestones) --------------------


func load_case_library(_category: String = "", _difficulty: String = "") -> void:
	_not_implemented("load_case_library")


func load_case(_case_id: String) -> void:
	_not_implemented("load_case")


func validate_case(_case_id: String, _positions: Array) -> void:
	_not_implemented("validate_case")


func request_case_hint(_case_id: String, _level: int) -> void:
	_not_implemented("request_case_hint")


func load_user_stats() -> void:
	_not_implemented("load_user_stats")


func load_user_achievements() -> void:
	_not_implemented("load_user_achievements")


func load_ranking(_limit: int = 10) -> void:
	_not_implemented("load_ranking")


func set_tutorial_completed(_completed: bool) -> void:
	_not_implemented("set_tutorial_completed")


func login(_email: String, _password: String) -> void:
	_not_implemented("login")


func register_user(
	_username: String, _email: String, _password: String, _avatar: String
) -> void:
	_not_implemented("register_user")


func start_timed_match(_case_id: String, _time_limit_seconds: int) -> void:
	_not_implemented("start_timed_match")


func finish_timed_match(_match_id: String, _payload: Dictionary) -> void:
	_not_implemented("finish_timed_match")


func create_versus_match(_case_id: String) -> void:
	_not_implemented("create_versus_match")


func join_versus_match(_match_id: String) -> void:
	_not_implemented("join_versus_match")


func load_open_versus_matches() -> void:
	_not_implemented("load_open_versus_matches")


func update_versus_progress(_match_id: String, _progress: float) -> void:
	_not_implemented("update_versus_progress")


func load_versus_progress(_match_id: String) -> void:
	_not_implemented("load_versus_progress")


func submit_versus_solution(_match_id: String, _payload: Dictionary) -> void:
	_not_implemented("submit_versus_solution")


func _not_implemented(method_name: String) -> void:
	push_warning("APIService.%s: NOT_IMPLEMENTED (M2)" % method_name)
	api_error.emit(0, "NOT_IMPLEMENTED")


# --- HTTP core ---------------------------------------------------------------


func _api_request(
	method: int, path: String, query: Dictionary, body: Variant, error_key: String
) -> Dictionary:
	if access_token.is_empty():
		return _session_required()
	await _refresh_if_needed()
	if access_token.is_empty():
		return {
			"status": 401,
			"data": null,
			"code": "UNAUTHORIZED",
			"message": "UNAUTHORIZED",
			"transport_error": false,
		}

	var payload := "" if body == null else JSON.stringify(body)
	var result := await _send(
		method, _build_url(path, query), payload, error_key, true, "application/json"
	)
	if int(result.get("status", 0)) == 401 and not _refresh_token.is_empty():
		if await _refresh_session():
			result = await _send(
				method, _build_url(path, query), payload, error_key, true, "application/json"
			)
	if int(result.get("status", 0)) == 401:
		clear_session()
	return result


## One HTTPRequest node per request; it is freed once the signal arrives.
func _send(
	method: int,
	url: String,
	payload: String,
	error_key: String,
	with_auth: bool,
	content_type: String
) -> Dictionary:
	var headers := PackedStringArray()
	if with_auth and not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	if not content_type.is_empty() and not payload.is_empty():
		headers.append("Content-Type: " + content_type)

	var http := HTTPRequest.new()
	http.timeout = AppConfig.http_timeout()
	add_child(http)

	var started := Time.get_ticks_msec()
	var error := http.request(url, headers, method, payload)
	if error != OK:
		http.queue_free()
		return _transport_failure()

	var completed: Array = await http.request_completed
	http.queue_free()
	last_request_ms = Time.get_ticks_msec() - started

	var result_code := int(completed[0])
	var status := int(completed[1])
	var raw_body: PackedByteArray = completed[3]
	if result_code != HTTPRequest.RESULT_SUCCESS:
		return _transport_failure()

	var data: Variant = _parse_body(raw_body)
	if status >= 200 and status < 300:
		_set_offline_mode(false)
		return {
			"status": status,
			"data": data,
			"code": "",
			"message": "",
			"transport_error": false,
		}
	return {
		"status": status,
		"data": data,
		"code": _stable_code(status),
		"message": _extract_error_message(data, error_key, status),
		"transport_error": false,
	}


func _build_url(path: String, query: Dictionary) -> String:
	var url := AppConfig.api_base() + path
	var parts := PackedStringArray()
	for key in query.keys():
		var value: Variant = query[key]
		if value == null:
			continue
		var text := str(value).strip_edges()
		if text.is_empty():
			continue
		parts.append("%s=%s" % [String(key).uri_encode(), text.uri_encode()])
	if not parts.is_empty():
		url += "?" + "&".join(parts)
	return url


func _parse_body(bytes: PackedByteArray) -> Variant:
	if bytes.is_empty():
		return {}
	var text := bytes.get_string_from_utf8()
	if text.strip_edges().is_empty():
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	if json.data == null:
		return {}
	return json.data


func _extract_error_message(data: Variant, error_key: String, status: int) -> String:
	if data is Dictionary:
		var candidates: Array[String] = []
		if not error_key.is_empty():
			candidates.append(error_key)
		for key in ERROR_KEYS:
			if key != error_key:
				candidates.append(key)
		var machine_code := ""
		for key in candidates:
			if not data.has(key):
				continue
			var text := _flatten_message(data[key])
			if text.is_empty():
				continue
			if _looks_like_machine_code(text):
				if machine_code.is_empty():
					machine_code = text
				continue
			return text.left(MAX_ERROR_LENGTH)
		if not machine_code.is_empty():
			return machine_code
	return _stable_code(status)


## Gateway errors carry {"error":"forbidden","message":"Ruta de uso interno"}:
## the symbolic value is useful as a fallback, never as the player-facing text.
func _looks_like_machine_code(text: String) -> bool:
	if text.is_empty() or text.length() > 40:
		return false
	for index in text.length():
		var code := text.unicode_at(index)
		var is_lower := code >= 97 and code <= 122
		var is_digit := code >= 48 and code <= 57
		if not (is_lower or is_digit or code == 95):
			return false
	return true


func _flatten_message(value: Variant) -> String:
	if value is String:
		return (value as String).strip_edges()
	if value is Array:
		var parts := PackedStringArray()
		for item in value:
			var text := _flatten_message(item)
			if not text.is_empty():
				parts.append(text)
		return "; ".join(parts).strip_edges()
	if value is Dictionary:
		for key in ERROR_KEYS:
			if (value as Dictionary).has(key):
				var inner := _flatten_message(value[key])
				if not inner.is_empty():
					return inner
	return ""


func _stable_code(status: int) -> String:
	match status:
		400:
			return "BAD_REQUEST"
		401:
			return "UNAUTHORIZED"
		403:
			return "FORBIDDEN"
		404:
			return "NOT_FOUND"
		409:
			return "CONFLICT"
		422:
			return "UNPROCESSABLE_ENTITY"
	if status >= 500:
		return "SERVER_ERROR"
	return "HTTP_%d" % status


func _session_required() -> Dictionary:
	return {
		"status": 401,
		"data": null,
		"code": "SESSION_REQUIRED",
		"message": "SESSION_REQUIRED",
		"transport_error": false,
	}


func _transport_failure() -> Dictionary:
	_set_offline_mode(true)
	return {
		"status": 0,
		"data": null,
		"code": "CONNECTION_ERROR",
		"message": "CONNECTION_ERROR",
		"transport_error": true,
	}


func _set_offline_mode(enabled: bool) -> void:
	if offline_mode == enabled:
		return
	offline_mode = enabled
	offline_mode_changed.emit(enabled)


# --- Token refresh -----------------------------------------------------------


func _refresh_if_needed() -> void:
	if _refresh_token.is_empty() or _access_expires_at <= 0.0:
		return
	if Time.get_unix_time_from_system() < _access_expires_at - AppConfig.refresh_margin():
		return
	await _refresh_session()


## Single flight: concurrent callers wait for the refresh already in progress
## instead of starting another one. Returns false and clears the session when
## the refresh fails; the caller reports UNAUTHORIZED.
func _refresh_session() -> bool:
	if _refreshing:
		return await _refresh_finished
	if _refresh_token.is_empty():
		return false

	_refreshing = true
	var client_id := _client_id if not _client_id.is_empty() else AppConfig.client_id()
	var form := {
		"grant_type": "refresh_token",
		"client_id": client_id,
		"refresh_token": _refresh_token,
	}
	var result := await _send(
		HTTPClient.METHOD_POST,
		_token_url(),
		_encode_form(form),
		"error",
		false,
		"application/x-www-form-urlencoded"
	)

	var success := false
	if int(result.get("status", 0)) == 200 and result.get("data") is Dictionary:
		var data: Dictionary = result["data"]
		var new_access := str(data.get("access_token", "")).strip_edges()
		if not new_access.is_empty():
			access_token = new_access
			var new_refresh := str(data.get("refresh_token", "")).strip_edges()
			if not new_refresh.is_empty():
				_refresh_token = new_refresh
			var expires_in := float(data.get("expires_in", 0))
			_access_expires_at = (
				Time.get_unix_time_from_system() + expires_in if expires_in > 0.0 else 0.0
			)
			success = true
	if not success:
		clear_session()

	_refreshing = false
	_refresh_finished.emit(success)
	return success


func _token_url() -> String:
	return "%s/realms/%s/protocol/openid-connect/token" % [
		AppConfig.keycloak_base(), AppConfig.realm()
	]


func _encode_form(fields: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in fields.keys():
		parts.append(
			"%s=%s" % [String(key).uri_encode(), str(fields[key]).uri_encode()]
		)
	return "&".join(parts)
