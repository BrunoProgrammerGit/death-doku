extends Node

const AUDIO_FILES := {
	"menu_button": preload("res://assets/audio/botones/boton-menu-principal.mp3"),
	"settings_button": preload("res://assets/audio/botones/boton-menu-ajustes.mp3"),
	"breeze": preload("res://assets/audio/brisa/brisa.mp3"),
	"countdown": preload("res://assets/audio/cuenta regresiva/cuenta-regresiva.mp3"),
	"game_over": preload("res://assets/audio/game over/game-over.mp3"),
	"hint": preload("res://assets/audio/hints/sonido-hint.mp3"),
	"correct_answer": preload("res://assets/audio/respuesta correcta/respuesta-correcta.mp3"),
	"incorrect_answer": preload("res://assets/audio/respuesta incorrecta/respuesta-incorrecta.mp3"),
	"case_start": preload("res://assets/audio/iniciar caso/iniciar-caso.mp3"),
	"lamp": preload("res://assets/audio/lampara/lampara.mp3"),
	"background": preload("res://assets/audio/musica de fondo/musica-fondo.mp3"),
	"versus_music": preload("res://assets/audio/musica de fondo modo vs/musica-fondo-versus.mp3"),
	"character_select": preload("res://assets/audio/seleccionar personaje/seleccionar-personaje.mp3"),
	"time_expired": preload("res://assets/audio/tiempo agotado/tiempo-agotado.mp3"),
	"victory": preload("res://assets/audio/victoria/victoria.mp3"),
	"ui_click": preload("res://assets/audio/ui/ui_click.ogg"),
	"ui_toggle": preload("res://assets/audio/ui/ui_toggle.ogg"),
	"board_place": preload("res://assets/audio/ui/board_place.ogg"),
	"board_remove": preload("res://assets/audio/ui/board_remove.ogg"),
}

var music_volume_db := 0.0
var effects_volume_db := 0.0
var ambience_volume_db := 0.0

var _music_player: AudioStreamPlayer
var _ambience_players: Dictionary = {}
var _active_music_id := ""


func _ready() -> void:
	_ensure_audio_bus("Music")
	_ensure_audio_bus("SFX")
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = "Music"
	_music_player.volume_db = music_volume_db
	add_child(_music_player)
	for sound_id in ["breeze", "lamp"]:
		var player := AudioStreamPlayer.new()
		player.name = "%sAmbiencePlayer" % sound_id.capitalize()
		player.bus = "SFX"
		player.volume_db = ambience_volume_db
		add_child(player)
		_ambience_players[sound_id] = player
	AudioPreferences.apply_preferences()


func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, bus_name)


func play_effect(sound_id: String) -> void:
	if not AUDIO_FILES.has(sound_id) or sound_id in ["breeze", "lamp", "background", "versus_music"]:
		return
	var stream := _load_audio(sound_id)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = effects_volume_db
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func play_music(music_id: String = "background") -> void:
	if music_id not in ["background", "versus_music"] or music_id == _active_music_id:
		return
	var stream := _load_audio(music_id)
	if stream == null:
		return
	var looping_stream := stream.duplicate() as AudioStreamMP3
	looping_stream.loop = true
	_music_player.stop()
	_music_player.stream = looping_stream
	_music_player.play()
	_active_music_id = music_id


func stop_music() -> void:
	_music_player.stop()
	_music_player.stream = null
	_active_music_id = ""


func play_menu_ambience() -> void:
	play_ambience("breeze")
	play_ambience("lamp")


func stop_menu_ambience() -> void:
	stop_ambience("breeze")
	stop_ambience("lamp")


func play_ambience(sound_id: String) -> void:
	if sound_id not in ["breeze", "lamp"]:
		return
	var player := _ambience_players.get(sound_id) as AudioStreamPlayer
	if player == null or player.playing:
		return
	var stream := _load_audio(sound_id)
	if stream == null:
		return
	var looping_stream := stream.duplicate() as AudioStreamMP3
	looping_stream.loop = true
	player.stream = looping_stream
	player.bus = "SFX"
	player.volume_db = ambience_volume_db
	player.play()


func stop_ambience(sound_id: String = "") -> void:
	var players := _ambience_players.values() if sound_id.is_empty() else [_ambience_players.get(sound_id)]
	for value: Variant in players:
		if value is AudioStreamPlayer:
			value.stop()
			value.stream = null


func set_music_volume_db(value: float) -> void:
	music_volume_db = value
	var bus_index := AudioServer.get_bus_index("Music")
	if bus_index >= 0:
		AudioServer.set_bus_volume_db(bus_index, value)


func set_effects_volume_db(value: float) -> void:
	effects_volume_db = value
	var bus_index := AudioServer.get_bus_index("SFX")
	if bus_index >= 0:
		AudioServer.set_bus_volume_db(bus_index, value)


func set_ambience_volume_db(value: float) -> void:
	ambience_volume_db = value
	for player_value: Variant in _ambience_players.values():
		if player_value is AudioStreamPlayer:
			player_value.volume_db = ambience_volume_db


func _load_audio(sound_id: String) -> AudioStream:
	return AUDIO_FILES.get(sound_id) as AudioStream
