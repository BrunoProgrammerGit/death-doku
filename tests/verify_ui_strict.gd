extends SceneTree

## Strict headless verification of the first sign-in and the profile screens.
##
## Covered:
## - every AuthModal state, including the new PROFILE step (ordinal 4 stays SUCCESS)
## - the browser-only waiting panel and its error texts
## - simulated profiles with no name, no avatar, both and explicit JSON nulls
## - the combined PUT /usuarios/users/me {name, avatar} and its validation
## - nullable response fields rendered by UserProfile, CaseLibrary, GameBoard,
##   CharacterCard and AuthModal through SafeText
## - no token/claim decoding in the client
##
## Run with:  powershell -File tests/run_all.ps1
## No real token, secret or credential is used: the stub serves fake literals.

const TestSupport = preload("res://tests/TestSupport.gd")
const DEFAULT_AVATAR := "res://assets/characters/default_character.svg"
const DEFAULT_AVATAR_TEXTURE: Texture2D = preload("res://assets/characters/default_character.svg")

var _api


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	_api.call("clear_session")
	_api.set("_refresh_token", "")
	_api.set("_client_id", "")
	_api.set("_dev_session", false)
	await process_frame

	await _test_safe_text()
	await _test_main_menu_background()
	await _test_translations()
	await _test_auth_modal_states()
	await _test_auth_modal_real_flow()
	await _test_waiting_texts()
	await _test_profile_step()
	await _test_profile_put()
	await _test_profile_put_failure()
	await _test_profile_best_times()
	await _test_user_profile_nulls()
	await _test_case_library_nulls()
	await _test_game_board_nulls()
	await _test_character_card_nulls()
	_test_no_token_decoding()

	_api.call("clear_session")
	var exit_code := TestSupport.finish("verify_ui_strict")
	quit(exit_code)


func _spawn(path: String) -> Node:
	var node: Node = load(path).instantiate()
	root.add_child(node)
	await process_frame
	await process_frame
	return node


func _test_main_menu_background() -> void:
	var menu := await _spawn("res://scenes/main_menu/main_menu.tscn")
	var background := menu.get_node_or_null("PixelUiBackground") as TextureRect
	var menu_theme := menu.theme as Theme
	TestSupport.check(
		background != null
			and background.texture != null
			and background.texture.resource_path == "res://Imagenes/Fondo.png",
		"main menu uses the investigation background image"
	)
	TestSupport.check(
		menu.get_node_or_null("PixelUiPaperTint") == null
			and menu.get_node_or_null("PixelUiFolderFrame") == null,
		"main menu shows the background image without a tint or frame"
	)
	if background != null:
		TestSupport.check(
			background.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED,
			"main menu background fills the viewport without distortion"
		)
	TestSupport.check(
		menu_theme != null
			and menu_theme.default_font != null
			and menu_theme.default_font.resource_path == "res://assets/fonts/PixelifySans.ttf",
		"main menu uses the shared Pixelify Sans theme"
	)
	TestSupport.check(
		menu.find_child("TopBar", true, false) == null,
		"main menu has no top bar"
	)
	var buttons: Array = menu.get("main_buttons")
	var button_sizes_match := not buttons.is_empty()
	for button_value in buttons:
		var button := button_value as Button
		if button == null or button.custom_minimum_size != Vector2(250, 50):
			button_sizes_match = false
			break
	TestSupport.check(button_sizes_match, "center buttons are narrower to fit the gray background")
	var title_spacing := menu.find_child("MenuTitleSpacing", true, false) as Control
	TestSupport.check(
		title_spacing != null and title_spacing.custom_minimum_size.y == 36.0,
		"main menu title sits lower on the gray folder"
	)
	var center := menu.find_child("MenuCenter", true, false) as CenterContainer
	TestSupport.check(
		center != null
			and center.get_child_count() == 1
			and center.get_child(0) is VBoxContainer,
		"main menu buttons have no enclosing panel"
	)
	await _drop(menu)


func _drop(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	await process_frame


func _check_only_visible(modal: Node, visible_member: String, label: String) -> void:
	var members := [
		"_initial_box", "_waiting_box", "_error_box", "_avatar_box", "_success_box"
	]
	var wrong := ""
	for member in members:
		var control := modal.get(member) as Control
		if control == null:
			wrong = member + " (missing)"
			break
		var expected: bool = member == visible_member
		if control.visible != expected:
			wrong = member
			break
	TestSupport.check(wrong.is_empty(), "%s (wrong box: %s)" % [label, wrong])


func _state_names(modal: Node) -> Dictionary:
	var script := modal.get_script() as Script
	var constants: Dictionary = script.get_script_constant_map()
	var states: Variant = constants.get("State", {})
	return states if states is Dictionary else {}


func _set_state(modal: Node, state_name: String) -> void:
	var states := _state_names(modal)
	modal.call("_set_state", int(states.get(state_name, -1)))


func _state(modal: Node) -> int:
	return int(modal.get("_state"))


func _simulate_login(modal: Node, profile: Dictionary) -> void:
	_set_state(modal, "WAITING")
	_api.auth_login_succeeded.emit(profile)


func _test_safe_text() -> void:
	TestSupport.check(SafeText.text(null) == "", "SafeText.text(null) is empty")
	TestSupport.check(SafeText.text("<null>") == "", "SafeText.text(<null>) is empty")
	TestSupport.check(SafeText.text("null") == "", "SafeText.text(null string) is empty")
	TestSupport.check(SafeText.text("   ") == "", "SafeText.text(blank) is empty")
	TestSupport.check(SafeText.text(42) == "", "SafeText.text(non-string) is empty")
	TestSupport.check(SafeText.text("  Ana  ") == "Ana", "SafeText.text trims")
	TestSupport.check(SafeText.display(null, "—") == "—", "SafeText.display null fallback")
	TestSupport.check(SafeText.display(7) == "7", "SafeText.display number")
	TestSupport.check(SafeText.integer(null, 3) == 3, "SafeText.integer null fallback")
	TestSupport.check(SafeText.integer("5") == 5, "SafeText.integer numeric string")
	TestSupport.check(is_equal_approx(SafeText.number("1.5"), 1.5), "SafeText.number numeric string")


func _test_translations() -> void:
	var keys := [
		"AUTH_PROFILE_TITLE",
		"AUTH_PROFILE_HINT",
		"AUTH_PROFILE_NAME_LABEL",
		"AUTH_PROFILE_NAME_PLACEHOLDER",
		"AUTH_PROFILE_NAME_REQUIRED",
		"AUTH_PROFILE_NAME_TOO_LONG",
		"AUTH_PROFILE_AVATAR_LABEL",
		"AUTH_DEVICE_WAITING_HINT",
		"AUTH_DEVICE_MANUAL_HINT",
		"PROFILE_DEFAULT_NAME",
	]
	for key in keys:
		var translated := TranslationServer.translate(key)
		TestSupport.check(
			not translated.is_empty() and translated != key,
			"translation exists: %s" % key
		)
	TestSupport.check(
		TranslationServer.translate("PROFILE_DEFAULT_NAME") == "Jugador",
		"PROFILE_DEFAULT_NAME is Jugador in Spanish"
	)


func _test_auth_modal_states() -> void:
	var modal := await _spawn("res://scenes/user/AuthModal.tscn")
	var modal_content := modal.get_node_or_null("PixelUiContent") as Control
	var modal_theme := modal_content.theme as Theme if modal_content != null else null
	TestSupport.check(
		modal_content != null
			and modal_content.get_node_or_null("PixelUiBackground") is TextureRect
			and modal_theme != null
			and modal_theme.default_font != null
			and modal_theme.default_font.resource_path == "res://assets/fonts/PixelifySans.ttf",
		"login window uses the shared pixel-paper background and type"
	)
	var states := _state_names(modal)
	TestSupport.check(int(states.get("SUCCESS", -1)) == 4, "SUCCESS keeps ordinal 4")
	TestSupport.check(int(states.get("PROFILE", -1)) == 3, "PROFILE ordinal is 3")

	_set_state(modal, "INITIAL")
	_check_only_visible(modal, "_initial_box", "INITIAL shows only the initial box")
	TestSupport.check(
		(modal.get("_title") as Label).text == modal.tr("AUTH_LOGIN_TITLE"),
		"INITIAL title"
	)

	modal.set("_register_mode", true)
	_set_state(modal, "INITIAL")
	TestSupport.check(
		(modal.get("_title") as Label).text == modal.tr("AUTH_REGISTER_TITLE"),
		"register mode title"
	)
	modal.set("_register_mode", false)

	_set_state(modal, "WAITING")
	_check_only_visible(modal, "_waiting_box", "WAITING shows only the waiting box")
	TestSupport.check((modal.get("_hint") as Label).visible, "WAITING shows the hint")

	_set_state(modal, "ERROR")
	_check_only_visible(modal, "_error_box", "ERROR shows only the error box")
	_set_state(modal, "WAITING")
	_api.device_auth_failed.emit("expired_token")
	TestSupport.check(
		(modal.get("_error_message") as Label).text == modal.tr("AUTH_DEVICE_EXPIRED"),
		"ERROR maps expired_token"
	)

	_set_state(modal, "PROFILE")
	_check_only_visible(modal, "_avatar_box", "PROFILE shows only the profile box")
	TestSupport.check(
		(modal.get("_title") as Label).text == modal.tr("AUTH_PROFILE_TITLE"),
		"PROFILE title"
	)
	TestSupport.check(
		(modal.get("_hint") as Label).text == modal.tr("AUTH_PROFILE_HINT"),
		"PROFILE hint"
	)
	TestSupport.check(
		(modal.get("_name_input") as LineEdit).max_length == 100,
		"profile name max_length is 100"
	)

	_set_state(modal, "SUCCESS")
	_check_only_visible(modal, "_success_box", "SUCCESS shows only the success box")
	TestSupport.check(not (modal.get("_hint") as Label).visible, "SUCCESS hides the hint")

	TestSupport.assert_no_forbidden_text(modal, "AuthModal states never render null")
	await _drop(modal)


func _test_waiting_texts() -> void:
	var modal := await _spawn("res://scenes/user/AuthModal.tscn")
	_set_state(modal, "WAITING")
	var hint := modal.get("_hint") as Label
	var expected_hint := String(modal.tr("AUTH_DEVICE_WAITING_HINT"))
	TestSupport.check(hint.text == expected_hint, "WAITING uses AUTH_DEVICE_WAITING_HINT")
	TestSupport.check(
		expected_hint.to_lower().contains("navegador")
		and not expected_hint.to_lower().contains("código"),
		"WAITING hint directs the player to the browser"
	)

	_api.device_auth_code_ready.emit(
		{
			"user_code": "ABCD-1234",
			"verification_uri": "http://127.0.0.1:18180/verify",
			"verification_uri_complete": "http://127.0.0.1:18180/verify?code=ABCD-1234",
		}
	)
	TestSupport.check(
		(modal.get("_waiting_detail") as Control).visible,
		"device response shows the waiting detail"
	)
	var waiting_detail := modal.get("_waiting_detail") as VBoxContainer
	var actions := waiting_detail.get_child(0) as HBoxContainer
	TestSupport.check(
		waiting_detail.get_child_count() == 1
		and actions != null
		and actions.get_child_count() == 1
		and actions.get_child(0) is Button
		and (actions.get_child(0) as Button).text == modal.tr("AUTH_DEVICE_OPEN"),
		"waiting panel only offers the browser action"
	)
	var visible_texts: Array[String] = []
	TestSupport.collect_texts(modal, visible_texts)
	var shows_code_or_url := false
	for visible_text in visible_texts:
		if visible_text.contains("ABCD-1234") or visible_text.contains("http://127.0.0.1:18180/verify"):
			shows_code_or_url = true
			break
	TestSupport.check(
		not shows_code_or_url,
		"waiting panel does not display the code or verification URL"
	)

	modal.set("_verification_uri_complete", "")
	modal.call("_open_browser")
	var manual_hint := String(modal.tr("AUTH_DEVICE_MANUAL_HINT"))
	TestSupport.check(
		(modal.get("_status") as Label).text.contains(manual_hint),
		"invalid URL tells the player to retry"
	)

	_set_state(modal, "WAITING")
	_api.device_auth_failed.emit("unsafe_url")
	TestSupport.check(_state(modal) == int(_state_names(modal).get("ERROR", -1)), "unsafe_url goes to ERROR")
	TestSupport.check(
		(modal.get("_error_message") as Label).text.contains(manual_hint),
		"unsafe_url error tells the player to retry"
	)

	_api.device_auth_code_ready.emit(
		{"user_code": null, "verification_uri": null, "verification_uri_complete": null}
	)
	TestSupport.assert_no_forbidden_text(modal, "null device payload never renders null")
	await _drop(modal)


func _test_profile_step() -> void:
	var modal := await _spawn("res://scenes/user/AuthModal.tscn")
	var states := _state_names(modal)
	var profile_state := int(states.get("PROFILE", -1))
	var success_state := int(states.get("SUCCESS", -1))
	var cases := [
		{"label": "empty profile", "profile": {}, "expected": profile_state},
		{
			"label": "no name",
			"profile": {"name": null, "avatar": DEFAULT_AVATAR},
			"expected": profile_state,
		},
		{
			"label": "no avatar",
			"profile": {"name": "Ana", "avatar": null},
			"expected": profile_state,
		},
		{
			"label": "explicit null fields",
			"profile": {"name": null, "avatar": null},
			"expected": profile_state,
		},
		{
			"label": "literal null strings",
			"profile": {"name": "null", "avatar": "<null>"},
			"expected": profile_state,
		},
		{
			"label": "both fields",
			"profile": {"name": "Ana", "avatar": DEFAULT_AVATAR},
			"expected": success_state,
		},
	]
	for entry: Dictionary in cases:
		_simulate_login(modal, entry["profile"])
		TestSupport.check(
			_state(modal) == int(entry["expected"]),
			"profile %s -> state %d" % [entry["label"], int(entry["expected"])]
		)
		if _state(modal) == profile_state:
			var expected_name := SafeText.text(entry["profile"].get("name"), "")
			TestSupport.check(
				(modal.get("_name_input") as LineEdit).text == expected_name,
				"profile %s pre-fills only a safe name" % entry["label"]
			)
		TestSupport.assert_no_forbidden_text(
			modal, "profile %s never renders null" % entry["label"]
		)

	_simulate_login(modal, {})
	(modal.get("_name_input") as LineEdit).text = "   "
	modal.call("_save_profile")
	TestSupport.check(_state(modal) == profile_state, "blank name keeps the PROFILE step")
	TestSupport.check(
		(modal.get("_avatar_status") as Label).text == modal.tr("AUTH_PROFILE_NAME_REQUIRED"),
		"blank name shows AUTH_PROFILE_NAME_REQUIRED"
	)
	TestSupport.check(
		not (modal.get("_avatar_save") as Button).disabled,
		"blank name does not disable Save"
	)
	(modal.get("_name_input") as LineEdit).text = ""
	modal.call("_save_profile")
	TestSupport.check(
		(modal.get("_avatar_status") as Label).text == modal.tr("AUTH_PROFILE_NAME_REQUIRED"),
		"empty name is rejected"
	)
	(modal.get("_name_input") as LineEdit).max_length = 0
	(modal.get("_name_input") as LineEdit).text = "A".repeat(101)
	modal.call("_save_profile")
	TestSupport.check(
		_state(modal) == profile_state
		and (modal.get("_avatar_status") as Label).text == modal.tr("AUTH_PROFILE_NAME_TOO_LONG"),
		"name longer than 100 characters is rejected"
	)
	await _drop(modal)


func _test_auth_modal_real_flow() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"profile_fixture": "no_name"})
	_api.call("clear_session")
	var modal := await _spawn("res://scenes/user/AuthModal.tscn")
	modal.call("open_modal")
	TestSupport.check(_state(modal) == int(_state_names(modal).get("INITIAL", -1)), "open_modal opens INITIAL")
	modal.call("_start_flow")
	TestSupport.check(_state(modal) == int(_state_names(modal).get("WAITING", -1)), "real login request enters WAITING")
	for _attempt in 100:
		if _state(modal) != int(_state_names(modal).get("WAITING", -1)):
			break
		await TestSupport.wait(self, 0.1)
	TestSupport.check(_state(modal) == int(_state_names(modal).get("PROFILE", -1)), "real device flow reaches PROFILE for a new profile")
	TestSupport.assert_no_forbidden_text(modal, "real device flow renders no forbidden text")
	(modal.get("_name_input") as LineEdit).text = "  Ana  "
	modal.call("_save_profile")
	for _attempt in 30:
		if _state(modal) == int(_state_names(modal).get("SUCCESS", -1)):
			break
		await TestSupport.wait(self, 0.1)
	TestSupport.check(_state(modal) == int(_state_names(modal).get("SUCCESS", -1)), "real PUT reaches SUCCESS through auth_registered")
	var sent := await TestSupport.last_put(self)
	TestSupport.check(String(sent.get("name", "")) == "Ana", "real device-flow profile PUT trims name")
	TestSupport.check(String(sent.get("avatar", "")) == DEFAULT_AVATAR, "real device-flow profile PUT uses default avatar")
	_api.call("clear_session")
	await _drop(modal)

	var register_modal := await _spawn("res://scenes/user/AuthModal.tscn")
	register_modal.call("open_register_modal")
	TestSupport.check(bool(register_modal.get("_register_mode")), "open_register_modal sets registration mode")
	TestSupport.check(_state(register_modal) == int(_state_names(register_modal).get("WAITING", -1)), "registration starts real device flow")
	register_modal.call("_cancel")
	TestSupport.check(_state(register_modal) == int(_state_names(register_modal).get("INITIAL", -1)), "cancel returns to INITIAL")
	TestSupport.check(not bool(_api.call("is_device_login_active")), "cancel stops real device polling")
	TestSupport.assert_no_forbidden_text(register_modal, "canceled registration has safe text")
	await _drop(register_modal)
	await TestSupport.reset(self)


func _test_profile_put() -> void:
	await TestSupport.reset(self)
	_api.call("clear_session")
	_api.set("access_token", "stub-access-token")
	_api.set("_refresh_token", "")
	_api.set("_access_expires_at", 0.0)
	var modal := await _spawn("res://scenes/user/AuthModal.tscn")
	_simulate_login(modal, {})
	TestSupport.check(
		_state(modal) == int(_state_names(modal).get("PROFILE", -1)),
		"empty GET profile opens the PROFILE step"
	)
	(modal.get("_name_input") as LineEdit).text = "  Ana  "
	var flags := {"registered": false}
	var on_registered := func(_user: Dictionary) -> void: flags["registered"] = true
	_api.auth_registered.connect(on_registered)
	modal.call("_save_profile")
	for _attempt in 30:
		if flags["registered"]:
			break
		await TestSupport.wait(self, 0.1)
	if _api.auth_registered.is_connected(on_registered):
		_api.auth_registered.disconnect(on_registered)

	TestSupport.check(bool(flags["registered"]), "PUT profile emits auth_registered")
	TestSupport.check(
		_state(modal) == int(_state_names(modal).get("SUCCESS", -1)),
		"successful PUT moves to SUCCESS"
	)
	var sent := await TestSupport.last_put(self)
	TestSupport.check(
		String(sent.get("name", "")) == "Ana",
		"PUT sends the trimmed name (got %s)" % sent.get("name", "")
	)
	TestSupport.check(
		String(sent.get("avatar", "")) == DEFAULT_AVATAR,
		"PUT sends the default avatar when none is chosen"
	)
	_api.call("clear_session")
	await _drop(modal)
	await TestSupport.reset(self)


func _test_profile_put_failure() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"put_status": 400})
	_api.call("clear_session")
	_api.set("access_token", "stub-access-token")
	_api.set("_refresh_token", "")
	_api.set("_access_expires_at", 0.0)
	var modal := await _spawn("res://scenes/user/AuthModal.tscn")
	_simulate_login(modal, {})
	(modal.get("_name_input") as LineEdit).text = "Ana"
	modal.call("_save_profile")
	await TestSupport.wait(self, 0.6)
	TestSupport.check(
		_state(modal) == int(_state_names(modal).get("PROFILE", -1)),
		"failed PUT stays in PROFILE"
	)
	TestSupport.check(
		not (modal.get("_avatar_save") as Button).disabled,
		"failed PUT re-enables Save"
	)
	TestSupport.check(
		not (modal.get("_avatar_status") as Label).text.is_empty(),
		"failed PUT shows an error message"
	)
	TestSupport.assert_no_forbidden_text(modal, "failed PUT never renders null")
	_api.call("clear_session")
	await _drop(modal)
	await TestSupport.reset(self)


func _test_profile_best_times() -> void:
	var profile := await _spawn("res://scenes/user/UserProfile.tscn")
	_api.profile_stats_loaded.emit({
		"bestTimes": [
			{"caseId": "case-one", "mode": "CLASSIC", "bestTimeSeconds": 125},
			{"caseId": "case-two", "mode": "TIMED", "bestTimeSeconds": 62},
			{"caseId": "case-three", "mode": "VERSUS", "bestTimeSeconds": 0},
		]
	})
	await process_frame
	var stats_list := profile.get("_stats_list") as VBoxContainer
	var stat_texts: Array[String] = []
	TestSupport.collect_texts(stats_list, stat_texts)
	TestSupport.check(
		stat_texts.has("%s · %s · case-one: 00:02:05" % [profile.tr("PROFILE_BEST_TIME"), profile.tr("CASES_MODE_CLASSIC")])
		and stat_texts.has("%s · %s · case-two: 00:01:02" % [profile.tr("PROFILE_BEST_TIME"), profile.tr("CASES_MODE_TIMED")])
		and stat_texts.has("%s · %s · case-three: 00:00:00" % [profile.tr("PROFILE_BEST_TIME"), profile.tr("CASES_MODE_VERSUS")]),
		"profile renders the best-times response with distinct cases, modes and formatted seconds"
	)
	TestSupport.check(
		not stat_texts.has("%s · %s: —" % [profile.tr("PROFILE_BEST_TIME"), profile.tr("CASES_ANY_DIFFICULTY")]),
		"profile does not repeat the empty best-time fallback"
	)
	await _drop(profile)


func _test_user_profile_nulls() -> void:
	_api.call("clear_session")
	var profile := await _spawn("res://scenes/user/UserProfile.tscn")
	var profile_theme := profile.theme as Theme
	TestSupport.check(bool(profile.get("_login_panel").visible), "UserProfile without session shows sign-in panel")
	TestSupport.check(not bool(profile.get("_logout_button").visible), "UserProfile without session hides logout")
	TestSupport.check(
		profile_theme != null
			and profile_theme.default_font != null
			and profile_theme.default_font.resource_path == "res://assets/fonts/PixelifySans.ttf"
			and profile.get_node_or_null("PixelUiBackground") is TextureRect
			and (profile.get("_login_panel") as PanelContainer).get_theme_stylebox("panel") is StyleBoxTexture,
		"profile screen uses the shared pixel-paper theme"
	)
	TestSupport.check(
		(profile.get("_profile_name") as Label).autowrap_mode == TextServer.AUTOWRAP_WORD_SMART,
		"profile names wrap instead of overrunning their paper panel"
	)
	var fixtures := [
		{"label": "no name", "profile": {"name": null, "username": "ana", "avatar": DEFAULT_AVATAR}, "expected": "Jugador"},
		{"label": "no avatar", "profile": {"name": "Ana", "username": "ana", "avatar": null}, "expected": "Ana"},
		{"label": "both", "profile": {"name": "Ana", "username": "ana", "avatar": DEFAULT_AVATAR}, "expected": "Ana"},
		{"label": "JSON nulls", "profile": {"name": null, "username": null, "email": null, "avatar": null}, "expected": "Jugador"},
		{"label": "literal nulls", "profile": {"name": "null", "username": "<null>", "email": "null", "avatar": "<null>"}, "expected": "Jugador"},
	]
	for fixture: Dictionary in fixtures:
		_api.profile_loaded.emit(fixture["profile"])
		TestSupport.check(
			(profile.get("_profile_name") as Label).text == String(fixture["expected"]),
			"UserProfile %s fixture name" % fixture["label"]
		)
		TestSupport.assert_no_forbidden_text(profile, "UserProfile %s fixture has safe text" % fixture["label"])
	_api.set("access_token", "stub-access-token")
	_api.auth_login_succeeded.emit({"name": "Ana", "avatar": DEFAULT_AVATAR})
	TestSupport.check(not bool(profile.get("_login_panel").visible), "UserProfile with session hides sign-in panel")
	TestSupport.check(bool(profile.get("_logout_button").visible), "UserProfile with session shows logout")
	_api.logout()
	await process_frame
	TestSupport.check(bool(profile.get("_login_panel").visible), "auth_logged_out returns UserProfile to sign-in panel")
	TestSupport.check(
		(profile.get("_profile_name") as Label).text == profile.tr("PROFILE_LOGIN_REQUIRED"),
		"auth_logged_out restores translated sign-in text"
	)
	TestSupport.check(
		(profile.get("_profile_avatar") as TextureRect).texture == DEFAULT_AVATAR_TEXTURE,
		"profile without avatar restores default portrait"
	)
	_api.profile_stats_loaded.emit(
		{
			"solvedCases": null,
			"totalTime": null,
			"streak": null,
			"experience": null,
			"bestTimes": {"EASY": null},
		}
	)
	_api.achievements_loaded.emit(
		[{"title": null, "name": null, "description": null}]
	)
	_api.ranking_loaded.emit(
		[
			{"username": null, "name": null, "experience": null, "xp": null},
			{"username": "Detective".repeat(12), "experience": 100}
		]
	)
	await process_frame
	var ranking_list := profile.get("_ranking_list") as VBoxContainer
	TestSupport.check(
		ranking_list.get_child_count() == 2
			and (ranking_list.get_child(1) as Label).autowrap_mode == TextServer.AUTOWRAP_WORD_SMART,
		"long ranking names wrap within the responsive profile panel"
	)
	TestSupport.assert_no_forbidden_text(profile, "UserProfile never renders null")
	await _drop(profile)


func _test_case_library_nulls() -> void:
	await TestSupport.reset(self)
	var library := await _spawn("res://scenes/cases/CaseLibrary.tscn")
	for _frame in 240:
		if not bool(library.get("_cases_loading")):
			break
		await process_frame
	_api.case_library_loaded.emit([])
	await process_frame
	await process_frame
	var case_list := library.get("_case_list") as GridContainer
	var library_texts: Array[String] = []
	TestSupport.collect_texts(case_list, library_texts)
	var all_library_texts: Array[String] = []
	TestSupport.collect_texts(library, all_library_texts)
	TestSupport.check(
		case_list.get_child_count() == 0
		and not library_texts.has("Misterio en la biblioteca")
		and all_library_texts.has(library.tr("UI_TUTORIAL")),
		"CaseLibrary hides the local tutorial case but keeps its Tutorial button"
	)
	_api.case_library_loaded.emit([
		{"title": null, "category": null, "difficulty": null, "rows": null, "columns": null},
		{"title": "Archivo de prueba", "category": "HOGAR", "difficulty": "EASY", "rows": 1, "columns": 1},
	])
	await process_frame
	await process_frame
	var labels: Array[String] = []
	TestSupport.collect_texts(library, labels)
	var has_untitled := false
	for value in labels:
		if value == library.tr("CASES_UNTITLED"):
			has_untitled = true
	TestSupport.check(has_untitled, "case without title shows CASES_UNTITLED")
	TestSupport.check((library.get("_case_list") as GridContainer).get_child_count() == 2, "CaseLibrary renders server data without adding the local tutorial")
	TestSupport.assert_no_forbidden_text(library, "CaseLibrary never renders null")
	await _drop(library)
	await TestSupport.reset(self)


func _test_game_board_nulls() -> void:
	_api.selected_mode = "classic"
	_api.selected_case = {}
	var empty_board := await _spawn("res://scenes/board/GameBoard.tscn")
	TestSupport.check(
		(empty_board.get("_status") as Label).text == empty_board.tr("BOARD_SELECT_CASE"),
		"GameBoard handles empty selected case"
	)
	TestSupport.assert_no_forbidden_text(empty_board, "empty GameBoard has safe text")
	await _drop(empty_board)
	_api.selected_case = {"id": "stub-case"}
	var board := await _spawn("res://scenes/board/GameBoard.tscn")
	_api.case_loaded.emit({
		"id": "stub-case",
		"title": "Caso simulado",
		"category": "HOGAR",
		"rows": 1,
		"columns": 1,
		"cells": [{"x": 0, "y": 0, "occupable": true, "name": null}],
		"characters": [{"id": "personaje-1", "name": "Detective", "role": null, "description": null}],
		"clues": []
	})
	await process_frame
	TestSupport.check((board.get("_case_title") as Label).text == "Caso simulado", "GameBoard renders simulated case through APIService signal")
	TestSupport.check((board.get("_grid") as GridContainer).get_child_count() == 1, "GameBoard renders simulated grid")
	TestSupport.check((board.get("_status") as Label).text == board.tr("BOARD_READY"), "GameBoard renders populated state")
	_api.case_hint_received.emit({"text": null})
	TestSupport.check(
		(board.get("_status") as Label).text == board.tr("BOARD_HINT_READY"),
		"null hint falls back to BOARD_HINT_READY"
	)
	_api.versus_progress_received.emit({"rival": null, "me": null})
	_api.versus_result_received.emit(
		{"winnerId": null, "userId": null, "timeSeconds": null, "xpDelta": null, "bonus": null}
	)
	var dialog_text := ""
	for child in board.get_children():
		if child is AcceptDialog:
			dialog_text = (child as AcceptDialog).dialog_text
			break
	TestSupport.check(not dialog_text.is_empty(), "result dialog is created with null fields")
	TestSupport.check(
		not TestSupport.has_forbidden_text(dialog_text),
		"result dialog never renders null"
	)
	TestSupport.assert_no_forbidden_text(board, "GameBoard never renders null")
	await _drop(board)


func _test_character_card_nulls() -> void:
	var card := await _spawn("res://scenes/board/CharacterCard.tscn")
	card.call("setup", {"id": null, "name": null, "role": null, "description": null})
	TestSupport.check(
		(card.get("name_label") as Label).text == card.tr("CHARACTER_UNKNOWN"),
		"character without name shows CHARACTER_UNKNOWN"
	)
	TestSupport.assert_no_forbidden_text(card, "CharacterCard never renders null")
	await _drop(card)


func _test_no_token_decoding() -> void:
	var files := ["res://autoload/APIService.gd", "res://scenes/user/AuthModal.gd"]
	var suspects := ["id_token", "jwt", "base64", "preferred_username", "given_name", "decode"]
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		var found := ""
		for suspect in suspects:
			if text.to_lower().contains(suspect):
				found = suspect
				break
		TestSupport.check(found.is_empty(), "%s does not decode tokens (%s)" % [path, found])
