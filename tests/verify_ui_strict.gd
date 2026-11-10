extends SceneTree

## Strict headless verification of the first sign-in and the profile screens.
##
## Covered:
## - every AuthModal state, including the new PROFILE step (ordinal 4 stays SUCCESS)
## - the waiting/manual-copy texts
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

var _api


func _initialize() -> void:
	_run()


func _run() -> void:
	_api = root.get_node("APIService")
	_api.call("clear_session")
	_api.set("_refresh_token", "")
	_api.set("_client_id", "")
	_api.set("_dev_session", false)
	await process_frame

	await _test_safe_text()
	await _test_translations()
	await _test_auth_modal_states()
	await _test_waiting_texts()
	await _test_profile_step()
	await _test_profile_put()
	await _test_profile_put_failure()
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
		var expected := member == visible_member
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
	modal.call("_on_login_succeeded", profile)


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
	modal.call("_on_device_failed", "expired_token")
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
		expected_hint.to_lower().contains("código")
		and expected_hint.to_lower().contains("navegador"),
		"WAITING hint explains the code and the browser"
	)

	modal.call(
		"_on_device_code_ready",
		{
			"user_code": "ABCD-1234",
			"verification_uri": "http://127.0.0.1:18180/verify",
			"verification_uri_complete": "http://127.0.0.1:18180/verify?code=ABCD-1234",
		}
	)
	TestSupport.check(
		(modal.get("_user_code_label") as Label).text == "ABCD-1234",
		"device code reaches the label"
	)
	TestSupport.check(
		(modal.get("_waiting_detail") as Control).visible,
		"device code toggles the waiting detail"
	)

	modal.set("_verification_uri", "")
	modal.set("_verification_uri_complete", "")
	modal.call("_open_browser")
	var manual_hint := String(modal.tr("AUTH_DEVICE_MANUAL_HINT"))
	TestSupport.check(
		(modal.get("_status") as Label).text.contains(manual_hint),
		"invalid URL tells the player to copy by hand"
	)

	_set_state(modal, "WAITING")
	modal.call("_on_device_failed", "unsafe_url")
	TestSupport.check(_state(modal) == int(_state_names(modal).get("ERROR", -1)), "unsafe_url goes to ERROR")
	TestSupport.check(
		(modal.get("_error_message") as Label).text.contains(manual_hint),
		"unsafe_url error mentions the manual copy"
	)

	modal.call(
		"_on_device_code_ready",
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
			TestSupport.check(
				(modal.get("_name_input") as LineEdit).text == "",
				"profile %s leaves the name field empty" % entry["label"]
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
	await _drop(modal)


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


func _test_user_profile_nulls() -> void:
	_api.call("clear_session")
	var profile := await _spawn("res://scenes/user/UserProfile.tscn")
	profile.call("_on_profile_loaded", {"name": null, "username": null, "avatar": null})
	TestSupport.check(
		(profile.get("_profile_name") as Label).text == profile.tr("PROFILE_DEFAULT_NAME"),
		"profile without name shows PROFILE_DEFAULT_NAME"
	)
	profile.call("_on_profile_loaded", {"name": "null", "username": "<null>", "avatar": "null"})
	TestSupport.check(
		(profile.get("_profile_name") as Label).text == profile.tr("PROFILE_DEFAULT_NAME"),
		"literal null name shows PROFILE_DEFAULT_NAME"
	)
	profile.call(
		"_on_stats_loaded",
		{
			"solvedCases": null,
			"totalTime": null,
			"streak": null,
			"experience": null,
			"bestTimes": {"EASY": null},
		}
	)
	profile.call(
		"_on_achievements_loaded",
		[{"title": null, "name": null, "description": null}]
	)
	profile.call(
		"_on_ranking_loaded",
		[{"username": null, "name": null, "experience": null, "xp": null}]
	)
	TestSupport.assert_no_forbidden_text(profile, "UserProfile never renders null")
	await _drop(profile)


func _test_case_library_nulls() -> void:
	var library := await _spawn("res://scenes/cases/CaseLibrary.tscn")
	library.call(
		"_on_cases_loaded",
		[{"title": null, "category": null, "difficulty": null, "rows": null, "columns": null}]
	)
	var labels: Array[String] = []
	TestSupport.collect_texts(library, labels)
	var has_untitled := false
	for value in labels:
		if value == library.tr("CASES_UNTITLED"):
			has_untitled = true
	TestSupport.check(has_untitled, "case without title shows CASES_UNTITLED")
	TestSupport.assert_no_forbidden_text(library, "CaseLibrary never renders null")
	await _drop(library)


func _test_game_board_nulls() -> void:
	var board := await _spawn("res://scenes/board/GameBoard.tscn")
	board.call("_build_clues", [{"text": null}, {"text": "<null>"}, {"text": "Pista"}])
	board.call("_on_hint_received", {"text": null})
	TestSupport.check(
		(board.get("_status") as Label).text == board.tr("BOARD_HINT_READY"),
		"null hint falls back to BOARD_HINT_READY"
	)
	board.call("_on_versus_progress_received", {"rival": null, "me": null})
	board.call(
		"_show_result",
		false,
		{"winnerId": null, "timeSeconds": null, "xpDelta": null, "bonus": null}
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
