extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")


func _initialize() -> void:
	await _run()


func _run() -> void:
	await process_frame
	var audio_manager: Node = root.get_node("AudioManager")
	var audio_preferences: Node = root.get_node("AudioPreferences")
	var ui_manager: Node = root.get_node("UIManager")
	var music_bus := AudioServer.get_bus_index("Music")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	TestSupport.check(music_bus >= 0 and sfx_bus >= 0, "Music and SFX buses are available")
	if music_bus < 0 or sfx_bus < 0:
		quit(TestSupport.finish("verify_audio_settings"))
		return
	TestSupport.check(
		_audio_player_uses_expected_buses(audio_manager),
		"music and ambience players route through their intended buses"
	)

	var previous_music := float(audio_preferences.get("music_percent"))
	var previous_sfx := float(audio_preferences.get("sfx_percent"))
	audio_preferences.call("set_music_percent", 0.0)
	TestSupport.check(AudioServer.is_bus_mute(music_bus), "music slider supports full mute")
	audio_preferences.call("set_sfx_percent", 100.0)
	TestSupport.check(not AudioServer.is_bus_mute(sfx_bus), "muting music leaves SFX enabled")
	TestSupport.check(
		is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(sfx_bus)), 1.0),
		"SFX slider supports full volume independently"
	)
	audio_preferences.call("set_music_percent", 42.0)
	var stored := ConfigFile.new()
	TestSupport.check(
		stored.load("user://settings.cfg") == OK
			and is_equal_approx(float(stored.get_value("audio", "music_percent", -1.0)), 42.0),
		"audio preferences persist in user settings"
	)

	var previous_pause_state := paused
	paused = false
	ui_manager.call("open_audio_settings", true)
	await process_frame
	var modal: Node = ui_manager.get_child(ui_manager.get_child_count() - 1)
	TestSupport.check(paused and modal.process_mode == Node.PROCESS_MODE_ALWAYS, "modal pauses gameplay and remains processable")
	TestSupport.check(
		modal.find_child("ModalBackdrop", true, false) != null
			and modal.find_child("MusicSlider", true, false) != null,
		"modal creates an input-blocking backdrop and audio control"
	)
	modal.call("_close")
	for _frame in 12:
		await process_frame
	TestSupport.check(not paused, "closing modal restores the previous unpaused state")

	paused = true
	ui_manager.call("open_audio_settings", true)
	await process_frame
	var second_modal: Node = ui_manager.get_child(ui_manager.get_child_count() - 1)
	second_modal.call("_close")
	for _frame in 12:
		await process_frame
	TestSupport.check(paused, "closing modal preserves a pre-existing paused state")
	paused = false

	audio_preferences.call("set_music_percent", previous_music)
	audio_preferences.call("set_sfx_percent", previous_sfx)
	quit(TestSupport.finish("verify_audio_settings"))


func _audio_player_uses_expected_buses(audio_manager: Node) -> bool:
	var music_player := audio_manager.get("_music_player") as AudioStreamPlayer
	var ambience_players: Dictionary = audio_manager.get("_ambience_players")
	var breeze_player := ambience_players.get("breeze") as AudioStreamPlayer
	return (
		music_player != null
		and breeze_player != null
		and music_player.bus == "Music"
		and breeze_player.bus == "SFX"
	)
