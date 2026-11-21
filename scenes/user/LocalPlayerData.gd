extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const HISTORY_LIMIT := 100


static func load_locale() -> String:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return "es"
	var locale := str(config.get_value("settings", "language", "es"))
	return locale if locale in ["es", "en"] else "es"


static func save_locale(locale: String) -> bool:
	if locale not in ["es", "en"]:
		push_error("Unsupported locale: %s" % locale)
		return false
	var config := ConfigFile.new()
	var load_error := config.load(SETTINGS_PATH)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_error("Could not load local settings: %s" % error_string(load_error))
		return false
	config.set_value("settings", "language", locale)
	return _save_config(config)


static func history() -> Array:
	return _read_array("game", "history")


static func record_game(entry: Dictionary) -> bool:
	var config := _load_config()
	if config == null:
		return false
	var history_value: Variant = config.get_value("game", "history", [])
	var entries: Array = history_value if history_value is Array else []
	entries.push_front(entry.duplicate(true))
	while entries.size() > HISTORY_LIMIT:
		entries.pop_back()
	config.set_value("game", "history", entries)
	var count := int(config.get_value("game", "solved_cases", 0))
	if bool(entry.get("won", false)) and str(entry.get("mode", "")).to_lower() != "tutorial":
		count += 1
	config.set_value("game", "solved_cases", count)
	return _save_config(config)


static func mark_tutorial_completed() -> bool:
	var config := _load_config()
	if config == null:
		return false
	config.set_value("game", "tutorial_completed", true)
	return _save_config(config)


static func solved_cases() -> int:
	var config := _load_config()
	if config == null:
		return 0
	return maxi(0, int(config.get_value("game", "solved_cases", 0)))


static func tutorial_completed() -> bool:
	var config := _load_config()
	return config != null and bool(config.get_value("game", "tutorial_completed", false))


static func cached_array(key: String) -> Array:
	return _read_array("cache", key)


static func cache_array(key: String, entries: Array) -> bool:
	var config := _load_config()
	if config == null:
		return false
	config.set_value("cache", key, entries.duplicate(true))
	return _save_config(config)


static func _read_array(section: String, key: String) -> Array:
	var config := _load_config()
	if config == null:
		return []
	var value: Variant = config.get_value(section, key, [])
	return value if value is Array else []


static func _load_config() -> ConfigFile:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("Could not load local settings: %s" % error_string(error))
		return null
	return config


static func _save_config(config: ConfigFile) -> bool:
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Could not save local settings: %s" % error_string(error))
		return false
	return true
