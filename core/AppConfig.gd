class_name AppConfig
extends RefCounted

## Client configuration.
##
## Resolution order (first non-empty wins):
##   1. Environment variable (DEATHDOKU_*), useful for development and CI.
##   2. Optional `deathdoku.json` next to the executable (extension point for
##      exported builds; keys: api_base, keycloak_base, realm, client_id,
##      timeout_seconds, refresh_margin_seconds).
##   3. Custom project setting declared in project.godot under [deathdoku].
##
## No URLs are hardcoded here: every default lives in project.godot.

const SETTING_API_BASE := "deathdoku/api/base_url"
const SETTING_KEYCLOAK_BASE := "deathdoku/keycloak/base_url"
const SETTING_REALM := "deathdoku/keycloak/realm"
const SETTING_CLIENT_ID := "deathdoku/keycloak/client_id"
const SETTING_TIMEOUT := "deathdoku/http/timeout_seconds"
const SETTING_REFRESH_MARGIN := "deathdoku/http/refresh_margin_seconds"

const ENV_API_BASE := "DEATHDOKU_API_BASE"
const ENV_KEYCLOAK_BASE := "DEATHDOKU_KEYCLOAK_BASE"
const ENV_REALM := "DEATHDOKU_REALM"
const ENV_CLIENT_ID := "DEATHDOKU_CLIENT_ID"
const ENV_TIMEOUT := "DEATHDOKU_HTTP_TIMEOUT_SECONDS"
const ENV_REFRESH_MARGIN := "DEATHDOKU_REFRESH_MARGIN_SECONDS"

const CONFIG_FILE_NAME := "deathdoku.json"
const DEFAULT_TIMEOUT_SECONDS := 15.0
const DEFAULT_REFRESH_MARGIN_SECONDS := 60.0

static var _file_overrides: Dictionary = {}
static var _loaded := false


static func api_base() -> String:
	return _text("api_base", SETTING_API_BASE, ENV_API_BASE)


static func keycloak_base() -> String:
	return _text("keycloak_base", SETTING_KEYCLOAK_BASE, ENV_KEYCLOAK_BASE)


static func realm() -> String:
	return _text("realm", SETTING_REALM, ENV_REALM)


static func client_id() -> String:
	return _text("client_id", SETTING_CLIENT_ID, ENV_CLIENT_ID)


static func http_timeout() -> float:
	var value := _number("timeout_seconds", SETTING_TIMEOUT, ENV_TIMEOUT, DEFAULT_TIMEOUT_SECONDS)
	return value if value > 0.0 else DEFAULT_TIMEOUT_SECONDS


static func refresh_margin() -> float:
	var value := _number(
		"refresh_margin_seconds", SETTING_REFRESH_MARGIN, ENV_REFRESH_MARGIN, DEFAULT_REFRESH_MARGIN_SECONDS
	)
	return value if value >= 0.0 else DEFAULT_REFRESH_MARGIN_SECONDS


## Drops the cached values; the next read re-evaluates settings, env and file.
static func reload() -> void:
	_loaded = false
	_file_overrides.clear()


static func _text(file_key: String, setting_key: String, env_key: String) -> String:
	_ensure_loaded()
	var env_value := OS.get_environment(env_key).strip_edges()
	if not env_value.is_empty():
		return _trim_trailing_slash(env_value)
	var file_value := str(_file_overrides.get(file_key, "")).strip_edges()
	if not file_value.is_empty():
		return _trim_trailing_slash(file_value)
	return _trim_trailing_slash(str(ProjectSettings.get_setting(setting_key, "")))


static func _number(file_key: String, setting_key: String, env_key: String, fallback: float) -> float:
	_ensure_loaded()
	var env_value := OS.get_environment(env_key).strip_edges()
	if env_value.is_valid_float():
		return env_value.to_float()
	var file_value := str(_file_overrides.get(file_key, "")).strip_edges()
	if file_value.is_valid_float():
		return file_value.to_float()
	var setting_value: Variant = ProjectSettings.get_setting(setting_key, fallback)
	if setting_value is float or setting_value is int:
		return float(setting_value)
	var setting_text := str(setting_value).strip_edges()
	return setting_text.to_float() if setting_text.is_valid_float() else fallback


static func _trim_trailing_slash(value: String) -> String:
	var trimmed := value.strip_edges()
	while trimmed.ends_with("/"):
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	return trimmed


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_file_overrides = _load_file_overrides()


## Extension point: an exported build will read `deathdoku.json` next to the
## .exe. Malformed files are ignored on purpose: configuration must never
## prevent the client from booting.
static func _load_file_overrides() -> Dictionary:
	var path := OS.get_executable_path().get_base_dir().path_join(CONFIG_FILE_NAME)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
