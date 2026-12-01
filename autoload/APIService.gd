extends Node

## DeathDoku API client.
##
## Implemented flows: Keycloak device authorization grant and profile; case
## library, detail, validation and progressive hints; CLASSIC, TIMED and VERSUS
## match operations. Remaining milestone stubs emit feature_unavailable.
##
## Session rules:
## - Tokens live only in memory, never on disk and never in logs.
## - The device_code is kept in memory while polling and discarded on cancel.
## - A 401 triggers at most ONE refresh (single flight) and one retry.
## - A failed refresh clears the session and the endpoint reports UNAUTHORIZED.
## - Transport errors switch offline_mode on; a later success switches it off.
##
## The client never sends X-User-Id or X-Gateway-Secret: the gateway injects
## them after validating the bearer token.

signal api_error(status_code: int, message: String)
signal offline_mode_changed(enabled: bool)
signal backend_unavailable(status_code: int)
signal backend_available()
signal versus_queue_state_changed(active: bool)

signal auth_login_succeeded(user: Dictionary)
signal auth_registered(user: Dictionary)

## Local session cleared (memory only, always emitted by logout()).
signal auth_logged_out()
## The remote logout could not be completed (network error or unexpected
## status). The local session is already cleared: the player may close the
## browser session manually. Emitted only when logout() actually called the
## server.
signal auth_logout_warning()

## Device authorization grant. `code` carries user_code, verification_uri,
## verification_uri_complete, expires_in and interval; never the device_code.
signal device_auth_code_ready(code: Dictionary)
## Polling notices: authorization_pending or slow_down.
signal device_auth_notice(code: String)
## Terminal errors: expired_token, access_denied, connection_error,
## server_error, invalid_response, unsafe_url, not_configured.
signal device_auth_failed(code: String)

## Emitted by the M2 stubs instead of api_error: screens show a neutral empty
## state and UIManager does not raise an error toast.
signal feature_unavailable(feature: String)

signal case_library_loaded(case_summaries: Array)
signal case_loaded(case_data: Dictionary)
signal case_hint_received(hint: Dictionary)
signal admin_case_create_finished(result: Dictionary)
signal admin_cases_loaded(cases: Array)
signal admin_cases_load_failed(message: String)
signal admin_case_delete_finished(result: Dictionary)

signal classic_match_created(match_data: Dictionary)
signal classic_attempt_finished(result: Dictionary)

signal timed_match_created(match_data: Dictionary)
signal timed_match_finished(result: Dictionary)

signal versus_matches_loaded(matches: Array)
signal versus_match_created(match_data: Dictionary)
signal versus_match_joined(match_data: Dictionary)
signal versus_match_cancelled(match_data: Dictionary)
signal versus_progress_received(progress: Dictionary)
signal versus_result_received(result: Dictionary)
signal match_saga_status_received(status: Dictionary)

signal profile_loaded(profile: Dictionary)
signal profile_stats_loaded(stats: Dictionary)
signal achievements_loaded(achievements: Array)
signal ranking_loaded(entries: Array)
signal public_display_name_loaded(user_id: String, display_name: String)
signal history_loaded(entries: Array)

## Emitted when an in-flight refresh finishes. Private to the client: screens
## must not depend on it.
signal _refresh_finished(success: bool)

const ERROR_KEYS: Array[String] = ["error", "message", "detail"]
const MAX_ERROR_LENGTH := 300

## RFC 8628 / Keycloak device authorization grant.
const DEVICE_GRANT_TYPE := "urn:ietf:params:oauth:grant-type:device_code"
const DEVICE_MIN_INTERVAL := 5
const DEVICE_SLOW_DOWN_STEP := 5
const DEVICE_DEFAULT_EXPIRES_IN := 600

## Profile defaults and backend limits (UpdateProfileDTO: name 100, avatar 255).
const DEFAULT_AVATAR_PATH := "res://assets/characters/default_character.svg"
const PROFILE_NAME_MAX_LENGTH := 100
const PROFILE_AVATAR_MAX_LENGTH := 255

var access_token: String = ""
var current_user_id: String = ""
var current_user_roles: PackedStringArray = PackedStringArray()
var offline_mode: bool = false
var selected_case: Dictionary = {}
var selected_mode: String = "classic"
var _versus_queue_active: bool = false
var versus_queue_active: bool:
	get:
		return _versus_queue_active
	set(value):
		if _versus_queue_active == value:
			return
		_versus_queue_active = value
		versus_queue_state_changed.emit(value)
var classic_match_id: String = ""
var account_level: int = 1

## Duration of the last completed request, in milliseconds. Useful for
## diagnostics; it carries no payload data.
var last_request_ms: int = 0

var _refresh_token: String = ""
var _access_expires_at: float = 0.0
var _client_id: String = ""
var _refreshing: bool = false
## True when the current session came from DEATHDOKU_DEV_TOKEN: logout() must
## not call the remote endpoint with the test client.
var _dev_session: bool = false
## Bumped whenever the local session is discarded. In-flight refreshes and
## profile reads compare it after awaiting and drop their result, so a logout
## can never be undone by a late response.
var _session_generation: int = 0

var _device_generation: int = 0
var _device_polling: bool = false
var _device_code: String = ""
var _device_expires_at: float = 0.0
var _device_interval: int = DEVICE_MIN_INTERVAL
var _device_http: HTTPRequest
var _device_poll_timer: Timer
var _case_library_request_id: int = 0
var _case_detail_request_id: int = 0
var _case_hint_request_id: int = 0
var _retry_action: Callable
var _versus_progress_socket: WebSocketPeer
var _versus_progress_match_id: String = ""
var _versus_progress_retry_elapsed := 0.0
var _versus_progress_connecting := false
var _versus_progress_attempt := 0


func _ready() -> void:
	_adopt_dev_session()


func _process(delta: float) -> void:
	if _versus_progress_match_id.is_empty():
		return
	if _versus_progress_socket == null:
		if _versus_progress_connecting:
			return
		_versus_progress_retry_elapsed += delta
		if _versus_progress_retry_elapsed >= 3.0:
			_versus_progress_retry_elapsed = 0.0
			_open_versus_progress_stream.call_deferred(
				_versus_progress_match_id, _versus_progress_attempt
			)
		return

	_versus_progress_socket.poll()
	var state := _versus_progress_socket.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		_versus_progress_socket = null
		_versus_progress_retry_elapsed = 0.0
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	while _versus_progress_socket.get_available_packet_count() > 0:
		var packet := _versus_progress_socket.get_packet().get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(packet)
		if not parsed is Dictionary:
			continue
		var event := SafeText.text(parsed.get("event"), "")
		var progress: Variant = parsed.get("progress", null)
		if not progress is Dictionary:
			continue
		if event == "finished":
			versus_result_received.emit(progress)
			stop_versus_progress_stream()
			break
		elif event == "snapshot" or event == "progress":
			versus_progress_received.emit(progress)


func start_versus_progress_stream(match_id: String) -> void:
	var normalized_id := match_id.strip_edges()
	if normalized_id.is_empty() or normalized_id == _versus_progress_match_id:
		return
	stop_versus_progress_stream()
	_versus_progress_match_id = normalized_id
	_versus_progress_retry_elapsed = 0.0
	_open_versus_progress_stream.call_deferred(normalized_id, _versus_progress_attempt)


func stop_versus_progress_stream() -> void:
	_versus_progress_attempt += 1
	_versus_progress_match_id = ""
	_versus_progress_retry_elapsed = 0.0
	_versus_progress_connecting = false
	if _versus_progress_socket != null:
		_versus_progress_socket.close(1000, "match view closed")
		_versus_progress_socket = null


func _open_versus_progress_stream(match_id: String, attempt: int) -> void:
	if (
		match_id != _versus_progress_match_id
		or attempt != _versus_progress_attempt
		or _versus_progress_socket != null
		or _versus_progress_connecting
	):
		return
	_versus_progress_connecting = true
	await _refresh_if_needed()
	if attempt != _versus_progress_attempt:
		return
	if match_id != _versus_progress_match_id or access_token.is_empty():
		_versus_progress_connecting = false
		return
	var base_url := AppConfig.api_base().trim_suffix("/")
	if base_url.begins_with("https://"):
		base_url = "wss://" + base_url.substr(8)
	elif base_url.begins_with("http://"):
		base_url = "ws://" + base_url.substr(7)
	else:
		_versus_progress_connecting = false
		return
	var socket := WebSocketPeer.new()
	socket.handshake_headers = PackedStringArray([
		"Authorization: Bearer " + access_token,
	])
	_versus_progress_socket = socket
	var error := socket.connect_to_url(
		base_url + "/partidas/matches/versus/" + match_id.uri_encode() + "/progress/ws"
	)
	if error != OK:
		_versus_progress_socket = null
	_versus_progress_connecting = false


# --- Session -----------------------------------------------------------------


func has_session() -> bool:
	return not access_token.is_empty()


## Uses roles from the authenticated profile response only to decide whether
## admin controls should be shown. The API still enforces ADMIN authorization.
func has_role(role_name: String) -> bool:
	return has_session() and current_user_roles.has(role_name.strip_edges().to_upper())


func load_admin_cases() -> void:
	_load_admin_cases_async()


func _load_admin_cases_async() -> void:
	if not has_role("ADMIN"):
		api_error.emit(403, "ADMIN_REQUIRED")
		return
	var result := await _api_request(HTTPClient.METHOD_GET, "/casos/cases", {}, null, "message")
	var status := int(result.get("status", 0))
	var data: Variant = result.get("data", null)
	if status >= 200 and status < 300 and data is Array:
		admin_cases_loaded.emit(data)
		return
	var message := str(result.get("message", "No se pudieron cargar los casos."))
	if bool(result.get("transport_error", false)):
		message = "No se pudo conectar con el servidor."
	admin_cases_load_failed.emit(message)


func delete_admin_case(case_id: String) -> void:
	_delete_admin_case_async(case_id.strip_edges())


func _delete_admin_case_async(case_id: String) -> void:
	if not has_role("ADMIN"):
		admin_case_delete_finished.emit({"success": false, "message": "Se requiere una cuenta administradora."})
		return
	if case_id.is_empty():
		admin_case_delete_finished.emit({"success": false, "message": "Id de caso inválido."})
		return
	var result := await _api_request(HTTPClient.METHOD_DELETE, "/casos/admin/cases/" + case_id.uri_encode(), {}, null, "message")
	var status := int(result.get("status", 0))
	if status >= 200 and status < 300:
		admin_case_delete_finished.emit({"success": true, "id": case_id})
		return
	var message := str(result.get("message", "No se pudo borrar el caso."))
	if bool(result.get("transport_error", false)):
		message = "No se pudo conectar con el servidor."
	admin_case_delete_finished.emit({"success": false, "id": case_id, "message": message})


func create_admin_case(case_payload: Dictionary) -> void:
	_create_admin_case_async(case_payload.duplicate(true))


func _create_admin_case_async(case_payload: Dictionary) -> void:
	if not has_role("ADMIN"):
		admin_case_create_finished.emit({"success": false, "message": "Se requiere una cuenta administradora."})
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST, "/casos/admin/cases", {}, case_payload, "message"
	)
	var status := int(result.get("status", 0))
	if status >= 200 and status < 300:
		admin_case_create_finished.emit({"success": true, "data": result.get("data", {})})
		return
	var message := str(result.get("message", "No se pudo publicar el caso."))
	if bool(result.get("transport_error", false)):
		message = "No se pudo conectar con el servidor."
	var details: Variant = {}
	var response_data: Variant = result.get("data", {})
	if response_data is Dictionary:
		details = response_data.get("details", response_data.get("errors", {}))
		if details is Dictionary and details.get("errors", null) is Array:
			details = details["errors"]
	admin_case_create_finished.emit({
		"success": false, "message": message, "status": status, "details": details
	})


func set_retry_action(action: Callable) -> void:
	_retry_action = action


func clear_retry_action() -> void:
	_retry_action = Callable()


func can_retry_last_request() -> bool:
	return _retry_action.is_valid()


func retry_last_request() -> bool:
	if not _retry_action.is_valid():
		return false
	var action := _retry_action
	_retry_action = Callable()
	action.call_deferred()
	return true


func clear_session() -> void:
	stop_versus_progress_stream()
	versus_queue_active = false
	_session_generation += 1
	access_token = ""
	current_user_roles.clear()
	_refresh_token = ""
	_access_expires_at = 0.0
	_client_id = ""
	current_user_id = ""
	_dev_session = false
	classic_match_id = ""
	account_level = 1


## Logout is local-first: the session is cleared immediately, the player state
## is reset and auth_logged_out reaches the screens before any network call, so
## the UI never waits on Keycloak. The refresh token is revoked afterwards in
## the background; if that fails the player gets a discreet warning and can
## close the browser session manually.
##
## With a development session (DEATHDOKU_DEV_TOKEN) only memory is cleared: the
## endpoint is never called with the hopedoku-test client.
func logout() -> void:
	var refresh_token := _refresh_token
	var client_id := _client_id_value()
	var is_dev_session := _dev_session
	_invalidate_case_requests()
	cancel_device_login()
	clear_session()
	selected_case = {}
	selected_mode = "classic"
	auth_logged_out.emit()
	if is_dev_session or refresh_token.is_empty():
		return
	if not AppConfig.is_allowed_logout_url(AppConfig.logout_url()):
		auth_logout_warning.emit()
		return
	_revoke_refresh_token(client_id, refresh_token)


## POST /logout with client_id + refresh_token in the body (no Authorization).
## 200/204 mean the session is gone; 400 invalid_grant means it was already
## closed. Anything else only raises the discreet warning.
func _revoke_refresh_token(client_id: String, refresh_token: String) -> void:
	if client_id.is_empty() or refresh_token.is_empty():
		return
	var payload := _encode_form({"client_id": client_id, "refresh_token": refresh_token})
	var result := await _send(
		HTTPClient.METHOD_POST,
		AppConfig.logout_url(),
		payload,
		"error",
		false,
		"application/x-www-form-urlencoded",
		false
	)
	if bool(result.get("transport_error", false)):
		auth_logout_warning.emit()
		return
	var status := int(result.get("status", 0))
	if status == 200 or status == 204:
		return
	if status == 400 and _error_code(result.get("data", null)) == "invalid_grant":
		return
	auth_logout_warning.emit()


func _error_code(data: Variant) -> String:
	if data is Dictionary:
		return str((data as Dictionary).get("error", "")).strip_edges().to_lower()
	return ""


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
	_dev_session = true


# --- Users -------------------------------------------------------------------


func load_current_user() -> void:
	set_retry_action(Callable(self, "_load_current_user_async"))
	_load_current_user_async()


func _load_current_user_async() -> void:
	var profile := await _fetch_current_user(true)
	if profile.is_empty():
		return
	profile_loaded.emit(profile)


## Fetches GET /usuarios/users/me (the service creates the profile on first
## call). Returns {} on any failure; `report_errors` controls whether the
## failure surfaces through api_error (the login flow handles it silently).
func _fetch_current_user(report_errors: bool) -> Dictionary:
	if access_token.is_empty():
		if report_errors:
			api_error.emit(401, "SESSION_REQUIRED")
		return {}
	var session_generation := _session_generation
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/usuarios/users/me", {}, null, "error"
	)
	if session_generation != _session_generation:
		return {}
	if bool(result.get("transport_error", false)):
		if report_errors:
			api_error.emit(0, "CONNECTION_ERROR")
		return {}
	var status := int(result.get("status", 0))
	if status == 401:
		if report_errors:
			api_error.emit(401, "UNAUTHORIZED")
		return {}
	if status < 200 or status >= 300:
		if report_errors:
			api_error.emit(status, str(result.get("message", _stable_code(status))))
		return {}
	var data: Variant = result.get("data", {})
	var profile: Dictionary = data if data is Dictionary else {}
	var user_id := SafeText.text(profile.get("userId"), "")
	if not user_id.is_empty():
		current_user_id = user_id
	current_user_roles.clear()
	var roles: Variant = profile.get("roles", [])
	if roles is Array:
		for role: Variant in roles:
			var normalized_role := str(role).strip_edges().to_upper()
			if not normalized_role.is_empty() and not current_user_roles.has(normalized_role):
				current_user_roles.append(normalized_role)
	return profile


# --- Cases -------------------------------------------------------------------


func load_case_library(category: String = "", difficulty: String = "") -> void:
	_case_library_request_id += 1
	set_retry_action(Callable(self, "load_case_library").bind(category, difficulty))
	_load_case_library_async(category, difficulty, _case_library_request_id)


func load_user_stats() -> void:
	set_retry_action(Callable(self, "_load_user_stats_async"))
	_load_user_stats_async()


func _load_user_stats_async() -> void:
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/usuarios/users/me/stats", {}, null, "message"
	)
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
		return
	var status := int(result.get("status", 0))
	if status < 200 or status >= 300:
		api_error.emit(status, str(result.get("message", _stable_code(status))))
		return
	var data: Variant = result.get("data", null)
	if not data is Dictionary:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	var stats: Dictionary = data
	account_level = maxi(1, SafeText.integer(stats.get("level"), 1))
	profile_stats_loaded.emit(stats)


func _load_case_library_async(category: String, difficulty: String, request_id: int) -> void:
	var query: Dictionary = {}
	if not category.is_empty():
		if category not in [
			"HOGAR", "OFICINAS", "TRABAJO", "TURISTICO", "EXTERIORES", "MUSEO", "MISTERIO",
			"HOTEL", "TRANSPORTE", "TURISMO", "MANSION", "OCIO", "CIENCIA", "CULTURA",
			"CAMPO", "HISTORIA", "ESPIONAJE", "NÁUTICA", "AVENTURA", "CRIMEN", "CINE", "ESPACIO"
		]:
			_emit_case_error(400, "BAD_REQUEST")
			return
		query["category"] = category
	if not difficulty.is_empty():
		if difficulty not in ["EASY", "MEDIUM", "HARD", "EXPERT"]:
			_emit_case_error(400, "BAD_REQUEST")
			return
		query["difficulty"] = difficulty
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/casos/cases", query, null, "message", "case_library", request_id
	)
	if not _is_case_library_request_current(request_id) or bool(result.get("stale", false)):
		return
	if _case_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Array:
		_emit_case_error(502, "INVALID_RESPONSE")
		return
	case_library_loaded.emit(payload)


func load_case(case_id: String) -> void:
	_case_detail_request_id += 1
	set_retry_action(Callable(self, "load_case").bind(case_id))
	_load_case_async(case_id, _case_detail_request_id)


func _load_case_async(case_id: String, request_id: int) -> void:
	var safe_id := case_id.strip_edges()
	if safe_id.is_empty():
		_emit_case_error(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_GET,
		"/casos/cases/" + safe_id.uri_encode(),
		{},
		null,
		"message",
		"case_detail",
		request_id
	)
	if not _is_case_detail_request_current(request_id) or bool(result.get("stale", false)):
		return
	if _case_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Dictionary:
		_emit_case_error(502, "INVALID_RESPONSE")
		return
	var case_data: Dictionary = payload.duplicate(true)
	# Never let a malformed public response expose private answer data to screens.
	case_data.erase("solution")
	case_data.erase("killerId")
	case_data.erase("is_tutorial_mode")
	case_data.erase("localTutorial")
	case_data.erase("offlineDemo")
	case_loaded.emit(case_data)


func request_case_hint(case_id: String, level: int) -> void:
	_case_hint_request_id += 1
	set_retry_action(Callable(self, "request_case_hint").bind(case_id, level))
	_request_case_hint_async(case_id, level, _case_hint_request_id)


func _request_case_hint_async(case_id: String, level: int, request_id: int) -> void:
	var safe_id := case_id.strip_edges()
	if safe_id.is_empty() or level < 1:
		_emit_case_error(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_GET,
		"/casos/cases/" + safe_id.uri_encode() + "/hints",
		{"level": level},
		null,
		"message",
		"case_hint",
		request_id
	)
	if not _is_case_hint_request_current(request_id) or bool(result.get("stale", false)):
		return
	if _case_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Dictionary:
		_emit_case_error(502, "INVALID_RESPONSE")
		return
	case_hint_received.emit(payload)


func _case_request_failed(result: Dictionary) -> bool:
	if bool(result.get("transport_error", false)):
		_emit_case_error(0, "CONNECTION_ERROR")
		return true
	var status := int(result.get("status", 0))
	if status < 200 or status >= 300:
		var message := SafeText.text(result.get("message"), "HTTP_%d" % status)
		_emit_case_error(status, message)
		return true
	return false


func _emit_case_error(status: int, message: String) -> void:
	api_error.emit(status, message)


func _is_case_library_request_current(request_id: int) -> bool:
	return request_id == _case_library_request_id


func _is_case_detail_request_current(request_id: int) -> bool:
	return request_id == _case_detail_request_id


func _is_case_hint_request_current(request_id: int) -> bool:
	return request_id == _case_hint_request_id


func _invalidate_case_requests() -> void:
	_case_library_request_id += 1
	_case_detail_request_id += 1
	_case_hint_request_id += 1


func _is_case_request_current(scope: String, request_id: int) -> bool:
	match scope:
		"case_library":
			return _is_case_library_request_current(request_id)
		"case_detail":
			return _is_case_detail_request_current(request_id)
		"case_hint":
			return _is_case_hint_request_current(request_id)
	return true


func start_classic_match(case_id: String) -> void:
	set_retry_action(Callable(self, "start_classic_match").bind(case_id))
	_start_classic_match_async(case_id.strip_edges())


func _start_classic_match_async(case_id: String) -> void:
	if case_id.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST,
		"/partidas/matches/classic",
		{},
		{"caseId": case_id},
		"detail"
	)
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
		return
	var status := int(result.get("status", 0))
	if status < 200 or status >= 300:
		api_error.emit(status, str(result.get("message", _stable_code(status))))
		return
	var data: Variant = result.get("data", null)
	if not data is Dictionary:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	var match_data: Dictionary = data
	classic_match_id = SafeText.text(match_data.get("matchId"), "")
	if classic_match_id.is_empty():
		api_error.emit(502, "INVALID_RESPONSE")
		return
	classic_match_created.emit(match_data)


func submit_classic_attempt(
	match_id: String, positions: Array, attempt_id: String = ""
) -> String:
	var resolved_attempt_id := attempt_id.strip_edges()
	if resolved_attempt_id.is_empty():
		resolved_attempt_id = _new_uuid()
	set_retry_action(
		Callable(self, "_submit_classic_attempt_async").bind(
			match_id.strip_edges(), positions.duplicate(true), resolved_attempt_id
		)
	)
	_submit_classic_attempt_async(match_id.strip_edges(), positions, resolved_attempt_id)
	return resolved_attempt_id


func _submit_classic_attempt_async(
	match_id: String, positions: Array, attempt_id: String
) -> void:
	if match_id.is_empty() or positions.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST,
		"/partidas/matches/classic/" + match_id.uri_encode() + "/attempts",
		{},
		{"attemptId": attempt_id, "positions": positions},
		"detail"
	)
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
		return
	var status := int(result.get("status", 0))
	if status < 200 or status >= 300:
		api_error.emit(status, str(result.get("message", _stable_code(status))))
		return
	var data: Variant = result.get("data", null)
	if not data is Dictionary:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	classic_attempt_finished.emit(data)


func _new_uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0F) | 0x40
	bytes[8] = (bytes[8] & 0x3F) | 0x80
	return "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x" % [
		bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
		bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
	]


func load_user_achievements() -> void:
	set_retry_action(Callable(self, "_load_user_achievements_async"))
	_load_user_achievements_async()


func _load_user_achievements_async() -> void:
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/usuarios/users/me/achievements", {}, null, "message"
	)
	if _directory_request_failed(result, "load_user_achievements"):
		return
	var data: Variant = result.get("data", null)
	if not data is Array:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	achievements_loaded.emit(data)


func load_ranking(limit: int = 10) -> void:
	if limit < 1 or limit > 50:
		api_error.emit(400, "BAD_REQUEST")
		return
	set_retry_action(Callable(self, "load_ranking").bind(limit))
	_load_ranking_async(limit)


func _load_ranking_async(limit: int) -> void:
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/partidas/matches/ranking", {"limit": limit}, null, "detail"
	)
	if _directory_request_failed(result, "load_ranking"):
		return
	var data: Variant = result.get("data", null)
	if not data is Array:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	ranking_loaded.emit(data)


func load_public_display_name(user_id: String) -> void:
	var safe_id := user_id.strip_edges()
	if safe_id.is_empty() or access_token.is_empty():
		return
	_load_public_display_name_async(safe_id)


func _load_public_display_name_async(user_id: String) -> void:
	var result := await _api_request(
		HTTPClient.METHOD_GET,
		"/usuarios/users/" + user_id.uri_encode() + "/public-display-name",
		{},
		null,
		"message"
	)
	if (
		bool(result.get("stale", false))
		or int(result.get("status", 0)) < 200
		or int(result.get("status", 0)) >= 300
	):
		return
	var data: Variant = result.get("data", null)
	if data is Dictionary:
		public_display_name_loaded.emit(user_id, SafeText.text(data.get("displayName"), ""))


func load_match_history() -> void:
	set_retry_action(Callable(self, "_load_match_history_async"))
	_load_match_history_async()


func _load_match_history_async() -> void:
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/partidas/matches/history/me", {}, null, "detail"
	)
	if _directory_request_failed(result, "load_match_history"):
		return
	var data: Variant = result.get("data", null)
	if not data is Array:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	history_loaded.emit(data)


func _directory_request_failed(result: Dictionary, _feature: String) -> bool:
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
		return true
	var status := int(result.get("status", 0))
	if status < 200 or status >= 300:
		api_error.emit(status, str(result.get("message", _stable_code(status))))
		return true
	return false


func set_tutorial_completed(completed: bool) -> void:
	set_retry_action(Callable(self, "set_tutorial_completed").bind(completed))
	_set_tutorial_completed_async(completed)


func _set_tutorial_completed_async(completed: bool) -> void:
	var result := await _api_request(
		HTTPClient.METHOD_PUT, "/usuarios/users/me/tutorial", {}, {"completed": completed}, "message"
	)
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
	elif int(result.get("status", 0)) < 200 or int(result.get("status", 0)) >= 300:
		api_error.emit(
			int(result.get("status", 0)),
			str(result.get("message", _stable_code(int(result.get("status", 0)))))
		)


# --- Authentication (Keycloak device authorization grant) --------------------


## Starts the RFC 8628 flow: POST /auth/device, then poll the token endpoint.
## The device_code stays in this object; only the user_code and the
## verification URIs reach the UI.
func start_device_login() -> void:
	cancel_device_login()
	_device_generation += 1
	var generation := _device_generation
	_device_polling = true
	var client_id := _client_id_value()
	if client_id.is_empty() or AppConfig.keycloak_base().is_empty():
		_fail_device_login(generation, "not_configured")
		return
	# The required OIDC scopes are configured as default scopes on the Keycloak
	# client. Sending the space-delimited names here made Keycloak reject the
	# device request with invalid_scope.
	var payload := _encode_form({"client_id": client_id})
	var http := _new_device_http()
	_device_http = http
	var error := http.request(
		AppConfig.device_auth_url(), _form_headers(), HTTPClient.METHOD_POST, payload
	)
	if error != OK:
		_fail_device_login(generation, "connection_error")
		return
	http.request_completed.connect(_on_device_start_completed.bind(generation), CONNECT_ONE_SHOT)


func _on_device_start_completed(
	result_code: int,
	status: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	generation: int
) -> void:
	if generation != _device_generation:
		return
	_discard_device_http()
	if result_code != HTTPRequest.RESULT_SUCCESS:
		_fail_device_login(generation, "connection_error")
		return
	var data: Variant = _parse_body(body)
	if status < 200 or status >= 300 or not (data is Dictionary):
		_fail_device_login(generation, "server_error")
		return
	var payload: Dictionary = data
	var code := SafeText.text(payload.get("device_code"), "")
	var user_code := SafeText.text(payload.get("user_code"), "")
	var verification_uri := SafeText.text(payload.get("verification_uri"), "")
	var complete_uri := SafeText.text(payload.get("verification_uri_complete"), "")
	if code.is_empty() or user_code.is_empty() or verification_uri.is_empty():
		_fail_device_login(generation, "invalid_response")
		return
	if not AppConfig.is_allowed_verification_url(verification_uri):
		_fail_device_login(generation, "unsafe_url")
		return
	if not complete_uri.is_empty() and not AppConfig.is_allowed_verification_url(complete_uri):
		complete_uri = ""
	var expires_in := int(float(payload.get("expires_in", 0)))
	if expires_in <= 0:
		expires_in = DEVICE_DEFAULT_EXPIRES_IN
	_device_code = code
	_device_expires_at = Time.get_unix_time_from_system() + float(expires_in)
	_device_interval = maxi(
		int(float(payload.get("interval", DEVICE_MIN_INTERVAL))), DEVICE_MIN_INTERVAL
	)
	device_auth_code_ready.emit(
		{
			"user_code": user_code,
			"verification_uri": verification_uri,
			"verification_uri_complete": complete_uri,
			"expires_in": expires_in,
			"interval": _device_interval,
		}
	)
	_schedule_device_poll(generation)


func _schedule_device_poll(generation: int) -> void:
	_stop_device_poll_timer()
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = float(_device_interval)
	timer.timeout.connect(_on_device_poll_timer_timeout.bind(generation), CONNECT_ONE_SHOT)
	_device_poll_timer = timer
	add_child(timer)
	timer.start()


func _on_device_poll_timer_timeout(generation: int) -> void:
	_stop_device_poll_timer()
	if not _device_polling or generation != _device_generation:
		return
	if Time.get_unix_time_from_system() >= _device_expires_at:
		_fail_device_login(generation, "expired_token")
		return
	_issue_device_poll(generation)


func _issue_device_poll(generation: int) -> void:
	if _device_code.is_empty():
		_fail_device_login(generation, "invalid_response")
		return
	var payload := _encode_form(
		{
			"grant_type": DEVICE_GRANT_TYPE,
			"client_id": _client_id_value(),
			"device_code": _device_code,
		}
	)
	var http := _new_device_http()
	_device_http = http
	var error := http.request(
		AppConfig.token_url(), _form_headers(), HTTPClient.METHOD_POST, payload
	)
	if error != OK:
		_fail_device_login(generation, "connection_error")
		return
	http.request_completed.connect(_on_device_poll_completed.bind(generation), CONNECT_ONE_SHOT)


func _on_device_poll_completed(
	result_code: int,
	status: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	generation: int
) -> void:
	if generation != _device_generation:
		return
	_discard_device_http()
	if result_code != HTTPRequest.RESULT_SUCCESS:
		_fail_device_login(generation, "connection_error")
		return
	var data: Variant = _parse_body(body)
	if status == 200 and data is Dictionary:
		_complete_device_login(generation, data)
		return
	var error_code := ""
	if data is Dictionary:
		var error_payload: Dictionary = data
		error_code = str(error_payload.get("error", "")).strip_edges().to_lower()
	match error_code:
		"authorization_pending":
			device_auth_notice.emit("authorization_pending")
			_schedule_device_poll(generation)
		"slow_down":
			_device_interval += DEVICE_SLOW_DOWN_STEP
			device_auth_notice.emit("slow_down")
			_schedule_device_poll(generation)
		"expired_token":
			_fail_device_login(generation, "expired_token")
		"access_denied":
			_fail_device_login(generation, "access_denied")
		_:
			_fail_device_login(
				generation, "server_error" if status >= 500 else "invalid_response"
			)


## Stores the tokens in memory, loads the profile and tells the screens.
func _complete_device_login(generation: int, data: Dictionary) -> void:
	if generation != _device_generation:
		return
	if not _store_tokens(data):
		_fail_device_login(generation, "invalid_response")
		return
	_device_polling = false
	_device_code = ""
	_device_expires_at = 0.0
	_device_interval = DEVICE_MIN_INTERVAL
	var profile := await _fetch_current_user(false)
	if generation != _device_generation:
		return
	if not profile.is_empty():
		profile_loaded.emit(profile)
	auth_login_succeeded.emit(profile)


func _store_tokens(data: Dictionary) -> bool:
	var new_access := str(data.get("access_token", "")).strip_edges()
	if new_access.is_empty():
		return false
	access_token = new_access
	var new_refresh := str(data.get("refresh_token", "")).strip_edges()
	if not new_refresh.is_empty():
		_refresh_token = new_refresh
	var expires_in := float(data.get("expires_in", 0))
	_access_expires_at = (
		(Time.get_unix_time_from_system() + expires_in) if expires_in > 0.0 else 0.0
	)
	_client_id = _client_id_value()
	_dev_session = false
	_session_generation += 1
	return true


## Stops the timer, aborts the in-flight request and forgets the device_code.
func cancel_device_login() -> void:
	_device_generation += 1
	_device_polling = false
	_device_code = ""
	_device_expires_at = 0.0
	_device_interval = DEVICE_MIN_INTERVAL
	_stop_device_poll_timer()
	_abort_device_http()


func is_device_login_active() -> bool:
	return _device_polling


func _fail_device_login(generation: int, code: String) -> void:
	if generation != _device_generation:
		return
	_device_polling = false
	_device_code = ""
	_device_expires_at = 0.0
	_device_interval = DEVICE_MIN_INTERVAL
	_stop_device_poll_timer()
	_abort_device_http()
	device_auth_failed.emit(code)


func _stop_device_poll_timer() -> void:
	if is_instance_valid(_device_poll_timer):
		_device_poll_timer.stop()
		_device_poll_timer.queue_free()
	_device_poll_timer = null


func _new_device_http() -> HTTPRequest:
	_discard_device_http()
	var http := HTTPRequest.new()
	http.timeout = AppConfig.http_timeout()
	add_child(http)
	return http


func _discard_device_http() -> void:
	if is_instance_valid(_device_http):
		_device_http.queue_free()
	_device_http = null


func _abort_device_http() -> void:
	if is_instance_valid(_device_http):
		_device_http.cancel_request()
		_device_http.queue_free()
	_device_http = null


func _form_headers() -> PackedStringArray:
	return PackedStringArray(
		["Content-Type: application/x-www-form-urlencoded", "Accept: application/json"]
	)


func _client_id_value() -> String:
	if not _client_id.is_empty():
		return _client_id
	return AppConfig.client_id()


## Saves name and avatar together after the "Complete your profile" step:
## PUT /usuarios/users/me {"name": ..., "avatar": ...}. The backend accepts a
## name up to 100 characters and an avatar up to 255; the name is mandatory.
## Emits auth_registered with the updated profile on success.
func update_profile(name: String, avatar: String) -> void:
	set_retry_action(Callable(self, "update_profile").bind(name, avatar))
	_update_profile_async(name, avatar)


func _update_profile_async(name: String, avatar: String) -> void:
	var safe_name := name.strip_edges()
	var safe_avatar := avatar.strip_edges()
	if safe_avatar.is_empty():
		safe_avatar = DEFAULT_AVATAR_PATH
	if (
		safe_name.is_empty()
		or safe_name.length() > PROFILE_NAME_MAX_LENGTH
		or safe_avatar.length() > PROFILE_AVATAR_MAX_LENGTH
	):
		api_error.emit(400, "BAD_REQUEST")
		return
	var session_generation := _session_generation
	var result := await _api_request(
		HTTPClient.METHOD_PUT,
		"/usuarios/users/me",
		{},
		{"name": safe_name, "avatar": safe_avatar},
		"error"
	)
	if session_generation != _session_generation:
		return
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
	profile_loaded.emit(profile)
	auth_registered.emit(profile)


## Kept for compatibility with the avatar-only flow. New screens should call
## update_profile() so the name and avatar are saved in one request.
func update_avatar(avatar_path: String) -> void:
	set_retry_action(Callable(self, "update_avatar").bind(avatar_path))
	_update_avatar_async(avatar_path)


func _update_avatar_async(avatar_path: String) -> void:
	var path := avatar_path.strip_edges()
	if path.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var session_generation := _session_generation
	var result := await _api_request(
		HTTPClient.METHOD_PUT, "/usuarios/users/me", {}, {"avatar": path}, "error"
	)
	if session_generation != _session_generation:
		return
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
	profile_loaded.emit(profile)
	auth_registered.emit(profile)


## Kept for compatibility with the screens written for M1/M2: the client no
## longer handles passwords, so both entry points start the device flow.
func login(_email: String, _password: String) -> void:
	start_device_login()


func register_user(
	_username: String, _email: String, _password: String, _avatar: String
) -> void:
	start_device_login()


func start_timed_match(case_id: String, time_limit_seconds: int) -> void:
	set_retry_action(Callable(self, "start_timed_match").bind(case_id, time_limit_seconds))
	_start_timed_match_async(case_id.strip_edges(), time_limit_seconds)


func finish_timed_match(match_id: String, payload: Dictionary) -> void:
	set_retry_action(Callable(self, "finish_timed_match").bind(match_id, payload.duplicate(true)))
	_finish_timed_match_async(match_id.strip_edges(), payload)


func create_versus_match() -> void:
	set_retry_action(Callable(self, "create_versus_match"))
	_create_versus_match_async()


func join_versus_match(match_id: String) -> void:
	set_retry_action(Callable(self, "join_versus_match").bind(match_id))
	_join_versus_match_async(match_id.strip_edges())


func cancel_versus_match(match_id: String) -> void:
	set_retry_action(Callable(self, "cancel_versus_match").bind(match_id))
	_cancel_versus_match_async(match_id.strip_edges())


func load_open_versus_matches() -> void:
	set_retry_action(Callable(self, "load_open_versus_matches"))
	_load_open_versus_matches_async()


func update_versus_progress(match_id: String, progress: float) -> void:
	set_retry_action(Callable(self, "update_versus_progress").bind(match_id, progress))
	_update_versus_progress_async(match_id.strip_edges(), progress)


func load_versus_progress(match_id: String) -> void:
	set_retry_action(Callable(self, "load_versus_progress").bind(match_id))
	_load_versus_progress_async(match_id.strip_edges())


func submit_versus_solution(match_id: String, payload: Dictionary) -> void:
	set_retry_action(
		Callable(self, "submit_versus_solution").bind(match_id, payload.duplicate(true))
	)
	_submit_versus_solution_async(match_id.strip_edges(), payload)


func load_match_saga_status(match_id: String) -> void:
	set_retry_action(Callable(self, "load_match_saga_status").bind(match_id))
	_load_match_saga_status_async(match_id.strip_edges())


func _start_timed_match_async(case_id: String, time_limit_seconds: int) -> void:
	if case_id.is_empty() or time_limit_seconds < 60 or time_limit_seconds > 3600:
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST,
		"/partidas/matches/timed",
		{},
		{"caseId": case_id, "timeLimitSeconds": time_limit_seconds},
		"detail"
	)
	if _match_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Dictionary or SafeText.text(payload.get("matchId"), "").is_empty():
		api_error.emit(502, "INVALID_RESPONSE")
		return
	timed_match_created.emit(payload)


func _finish_timed_match_async(match_id: String, payload: Dictionary) -> void:
	if match_id.is_empty() or not _valid_solution_payload(payload):
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST,
		"/partidas/matches/timed/" + match_id.uri_encode() + "/finish",
		{}, payload, "detail"
	)
	if _match_request_failed(result):
		return
	var data: Variant = result.get("data", null)
	if not data is Dictionary or not (data.get("won", null) is bool):
		api_error.emit(502, "INVALID_RESPONSE")
		return
	timed_match_finished.emit(data)


func _create_versus_match_async() -> void:
	var result := await _api_request(
		HTTPClient.METHOD_POST, "/partidas/matches/versus", {}, {}, "detail"
	)
	if _match_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Dictionary or SafeText.text(payload.get("matchId"), "").is_empty():
		api_error.emit(502, "INVALID_RESPONSE")
		return
	versus_match_created.emit(payload)


func _join_versus_match_async(match_id: String) -> void:
	if match_id.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST,
		"/partidas/matches/versus/" + match_id.uri_encode() + "/join",
		{}, null, "detail"
	)
	if _match_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Dictionary or SafeText.text(payload.get("matchId"), "").is_empty():
		api_error.emit(502, "INVALID_RESPONSE")
		return
	versus_match_joined.emit(payload)


func _cancel_versus_match_async(match_id: String) -> void:
	if match_id.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_DELETE,
		"/partidas/matches/versus/" + match_id.uri_encode(),
		{},
		null,
		"detail"
	)
	if _match_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if (
		not payload is Dictionary
		or SafeText.text(payload.get("matchId"), "") != match_id
		or SafeText.text(payload.get("status"), "").to_upper() != "CANCELLED"
	):
		api_error.emit(502, "INVALID_RESPONSE")
		return
	versus_match_cancelled.emit(payload)


func _load_open_versus_matches_async() -> void:
	var result := await _api_request(
		HTTPClient.METHOD_GET, "/partidas/matches/versus/open", {}, null, "detail"
	)
	if _match_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Array:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	versus_matches_loaded.emit(payload)


func _update_versus_progress_async(match_id: String, progress: float) -> void:
	if match_id.is_empty() or not is_finite(progress) or progress < 0.0 or progress > 1.0:
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_PUT,
		"/partidas/matches/versus/" + match_id.uri_encode() + "/progress",
		{}, {"progress": progress}, "detail"
	)
	_match_request_failed(result)


func _load_versus_progress_async(match_id: String) -> void:
	if match_id.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_GET,
		"/partidas/matches/versus/" + match_id.uri_encode() + "/progress",
		{}, null, "detail"
	)
	if _match_request_failed(result):
		return
	var payload: Variant = result.get("data", null)
	if not payload is Dictionary:
		api_error.emit(502, "INVALID_RESPONSE")
		return
	if SafeText.text(payload.get("status"), "").to_upper() == "FINISHED":
		versus_result_received.emit(payload)
	else:
		versus_progress_received.emit(payload)


func _submit_versus_solution_async(match_id: String, payload: Dictionary) -> void:
	if match_id.is_empty() or not _valid_solution_payload(payload):
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_POST,
		"/partidas/matches/versus/" + match_id.uri_encode() + "/submit",
		{}, payload, "detail"
	)
	if _match_request_failed(result):
		return
	var data: Variant = result.get("data", null)
	if not data is Dictionary or SafeText.text(data.get("winnerId"), "").is_empty():
		api_error.emit(502, "INVALID_RESPONSE")
		return
	versus_result_received.emit(data)


func _load_match_saga_status_async(match_id: String) -> void:
	if match_id.is_empty():
		api_error.emit(400, "BAD_REQUEST")
		return
	var result := await _api_request(
		HTTPClient.METHOD_GET,
		"/partidas/matches/" + match_id.uri_encode() + "/saga",
		{}, null, "detail"
	)
	if _match_request_failed(result):
		return
	var data: Variant = result.get("data", null)
	if (
		not data is Dictionary
		or SafeText.text(data.get("matchId"), "") != match_id
		or not ["PENDING", "CONFIRMED", "CANCELLED"].has(
			SafeText.text(data.get("status"), "").to_upper()
		)
	):
		api_error.emit(502, "INVALID_RESPONSE")
		return
	match_saga_status_received.emit(data)


func _valid_solution_payload(payload: Dictionary) -> bool:
	var positions: Variant = payload.get("positions", null)
	if not (positions is Array) or positions.is_empty():
		return false
	var seen := {}
	for position: Variant in positions:
		if not position is Dictionary:
			return false
		var character_id := SafeText.text(position.get("characterId"), "")
		if character_id.is_empty() or seen.has(character_id):
			return false
		seen[character_id] = true
		if not (position.get("x") is int) or not (position.get("y") is int):
			return false
		if int(position["x"]) < 0 or int(position["y"]) < 0:
			return false
	return true


func _match_request_failed(result: Dictionary) -> bool:
	if bool(result.get("transport_error", false)):
		api_error.emit(0, "CONNECTION_ERROR")
		return true
	var status := int(result.get("status", 0))
	if status < 200 or status >= 300:
		api_error.emit(status, SafeText.text(result.get("message"), _stable_code(status)))
		return true
	return false


func _not_implemented(method_name: String) -> void:
	push_warning("APIService.%s: not implemented yet" % method_name)
	feature_unavailable.emit(method_name)


# --- HTTP core ---------------------------------------------------------------


func _api_request(
	method: int,
	path: String,
	query: Dictionary,
	body: Variant,
	error_key: String,
	request_scope: String = "",
	request_id: int = -1
) -> Dictionary:
	if not _is_case_request_current(request_scope, request_id):
		return {"stale": true}
	if access_token.is_empty():
		return _session_required()
	await _refresh_if_needed()
	if not _is_case_request_current(request_scope, request_id):
		return {"stale": true}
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
		method,
		_build_url(path, query),
		payload,
		error_key,
		true,
		"application/json",
		request_scope.is_empty()
	)
	if (
		int(result.get("status", 0)) == 401
		and not _refresh_token.is_empty()
		and _is_case_request_current(request_scope, request_id)
	):
		if await _refresh_session():
			if not _is_case_request_current(request_scope, request_id):
				return {"stale": true}
			result = await _send(
				method,
				_build_url(path, query),
				payload,
				error_key,
				true,
				"application/json",
				request_scope.is_empty()
			)
	if (
		int(result.get("status", 0)) == 401
		and _is_case_request_current(request_scope, request_id)
	):
		clear_session()
	if not _is_case_request_current(request_scope, request_id):
		return {"stale": true}
	if not request_scope.is_empty():
		if bool(result.get("transport_error", false)):
			_set_offline_mode(true)
		elif int(result.get("status", 0)) >= 200 and int(result.get("status", 0)) < 300:
			_set_offline_mode(false)
	return result


## One HTTPRequest node per request; it is freed once the signal arrives.
func _send(
	method: int,
	url: String,
	payload: String,
	error_key: String,
	with_auth: bool,
	content_type: String,
	track_offline: bool = true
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
		backend_unavailable.emit(0)
		return _transport_failure(track_offline)

	var completed: Array = await http.request_completed
	http.queue_free()
	last_request_ms = Time.get_ticks_msec() - started

	var result_code := int(completed[0])
	var status := int(completed[1])
	var raw_body: PackedByteArray = completed[3]
	if result_code != HTTPRequest.RESULT_SUCCESS:
		backend_unavailable.emit(0)
		return _transport_failure(track_offline)

	var data: Variant = _parse_body(raw_body)
	if status < 500:
		clear_retry_action()
		backend_available.emit()
	if status >= 200 and status < 300:
		if track_offline:
			_set_offline_mode(false)
		return {
			"status": status,
			"data": data,
			"code": "",
			"message": "",
			"transport_error": false,
		}
	if status >= 500:
		backend_unavailable.emit(status)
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


func _transport_failure(track_offline: bool = true) -> Dictionary:
	if track_offline:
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
	var session_generation := _session_generation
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
	# A logout (or a failed session) while the request was in flight bumped the
	# generation: never restore tokens for a session that no longer exists.
	if session_generation == _session_generation:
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
	return AppConfig.token_url()


func _encode_form(fields: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in fields.keys():
		parts.append(
			"%s=%s" % [String(key).uri_encode(), str(fields[key]).uri_encode()]
		)
	return "&".join(parts)
