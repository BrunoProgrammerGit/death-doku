extends Node

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_MUSIC := 75.0
const DEFAULT_SFX := 85.0

var music_percent := DEFAULT_MUSIC
var sfx_percent := DEFAULT_SFX


func _ready() -> void:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_warning("Could not load audio preferences; using defaults.")
		return
	music_percent = _validated_percent(config.get_value("audio", "music_percent", DEFAULT_MUSIC), DEFAULT_MUSIC)
	sfx_percent = _validated_percent(config.get_value("audio", "sfx_percent", DEFAULT_SFX), DEFAULT_SFX)
	apply_preferences()


func set_music_percent(value: float) -> void:
	music_percent = clampf(value, 0.0, 100.0)
	_apply_bus("Music", music_percent)
	_save()


func set_sfx_percent(value: float) -> void:
	sfx_percent = clampf(value, 0.0, 100.0)
	_apply_bus("SFX", sfx_percent)
	_save()


func apply_preferences() -> void:
	_apply_bus("Music", music_percent)
	_apply_bus("SFX", sfx_percent)


func _apply_bus(bus_name: String, percent: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	AudioServer.set_bus_mute(bus_index, percent <= 0.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(percent / 100.0, 0.0001)))


func _validated_percent(value: Variant, fallback: float) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return fallback
	var percent := float(value)
	return clampf(percent, 0.0, 100.0) if is_finite(percent) else fallback


func _save() -> void:
	var config := ConfigFile.new()
	var load_error := config.load(SETTINGS_PATH)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		config = ConfigFile.new()
	config.set_value("audio", "music_percent", music_percent)
	config.set_value("audio", "sfx_percent", sfx_percent)
	var save_error := config.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("Could not save audio preferences: %s" % error_string(save_error))
