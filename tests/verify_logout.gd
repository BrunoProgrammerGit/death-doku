extends SceneTree

## Headless verification of the local-first logout contract.
##
## The suite checks:
## - the session and player state are cleared before the network call
## - POST logout is sent with the stub client/refresh token
## - 200/204 and 400 invalid_grant stay silent
## - a 5xx or an unsafe logout URL raises the discreet warning
## - a session without a refresh token never calls the network
##
## Run with:  powershell -File tests/run_all.ps1

const TestSupport = preload("res://tests/TestSupport.gd")

var _api


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	_api.call("clear_session")
	_api.set("_dev_session", false)
	await process_frame

	_test_device_poll_timer_cancels()
	await _test_successful_logout()
	await _test_invalid_grant_is_silent()
	await _test_server_error_warns()
	await _test_unsafe_url_warns_without_network()
	await _test_no_refresh_token_skips_network()

	_api.call("clear_session")
	var exit_code := TestSupport.finish("verify_logout")
	quit(exit_code)


func _test_device_poll_timer_cancels() -> void:
	_api.set("_device_generation", 20)
	_api.set("_device_polling", true)
	_api.set("_device_interval", 15)
	_api.call("_schedule_device_poll", 20)
	var timer := _api.get("_device_poll_timer") as Timer
	TestSupport.check(
		is_instance_valid(timer) and not timer.is_stopped(),
		"device authorization uses an explicitly managed poll timer"
	)
	_api.cancel_device_login()
	TestSupport.check(
		_api.get("_device_poll_timer") == null and not bool(_api.get("_device_polling")),
		"closing authentication stops and releases the active poll timer"
	)


func _fake_session() -> void:
	_api.call("clear_session")
	_api.set("access_token", "stub-access-token")
	_api.set("_refresh_token", "stub-refresh-token")
	_api.set("_access_expires_at", 0.0)
	_api.set("_client_id", "stub-client")
	_api.set("_dev_session", false)
	_api.set("selected_case", {"id": "stub-case"})
	_api.set("selected_mode", "timed")


func _connect_flag(signal_name: String, flag: Dictionary, key: String) -> Callable:
	var source: Signal = _api.get(signal_name)
	var callback := func() -> void: flag[key] = true
	source.connect(callback)
	return callback


func _disconnect_flag(signal_name: String, callback: Callable) -> void:
	var source: Signal = _api.get(signal_name)
	if source.is_connected(callback):
		source.disconnect(callback)


func _test_successful_logout() -> void:
	await TestSupport.reset(self)
	_fake_session()
	var flags := {"logged_out": false, "warning": false}
	var out_callback := _connect_flag("auth_logged_out", flags, "logged_out")
	var warn_callback := _connect_flag("auth_logout_warning", flags, "warning")
	_api.call("logout")
	TestSupport.check(bool(flags["logged_out"]), "logout emits auth_logged_out immediately")
	TestSupport.check(_api.get("access_token") == "", "logout clears the access token")
	TestSupport.check(_api.get("_refresh_token") == "", "logout clears the refresh token")
	TestSupport.check(_api.get("current_user_id") == "", "logout clears the user id")
	TestSupport.check(_api.get("selected_case") == {}, "logout clears the selected case")
	TestSupport.check(_api.get("selected_mode") == "classic", "logout resets the selected mode")
	await TestSupport.wait(self, 0.6)
	_disconnect_flag("auth_logged_out", out_callback)
	_disconnect_flag("auth_logout_warning", warn_callback)
	var state := await TestSupport.stub_state(self)
	TestSupport.check(int(state.get("logout_requests", 0)) == 1, "stub received one logout request")
	TestSupport.check(int(state.get("last_logout_status", 0)) == 204, "stub logout answered 204")
	TestSupport.check(not bool(flags["warning"]), "successful logout does not warn")


func _test_invalid_grant_is_silent() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"logout_status": 400})
	_fake_session()
	var flags := {"logged_out": false, "warning": false}
	var out_callback := _connect_flag("auth_logged_out", flags, "logged_out")
	var warn_callback := _connect_flag("auth_logout_warning", flags, "warning")
	_api.call("logout")
	await TestSupport.wait(self, 0.6)
	_disconnect_flag("auth_logged_out", out_callback)
	_disconnect_flag("auth_logout_warning", warn_callback)
	TestSupport.check(bool(flags["logged_out"]), "invalid_grant logout still clears locally")
	TestSupport.check(not bool(flags["warning"]), "400 invalid_grant is treated as already closed")
	var state := await TestSupport.stub_state(self)
	TestSupport.check(int(state.get("last_logout_status", 0)) == 400, "stub logout answered 400")


func _test_server_error_warns() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"logout_status": 500})
	_fake_session()
	var flags := {"logged_out": false, "warning": false}
	var out_callback := _connect_flag("auth_logged_out", flags, "logged_out")
	var warn_callback := _connect_flag("auth_logout_warning", flags, "warning")
	_api.call("logout")
	await TestSupport.wait(self, 0.6)
	_disconnect_flag("auth_logged_out", out_callback)
	_disconnect_flag("auth_logout_warning", warn_callback)
	TestSupport.check(bool(flags["logged_out"]), "server-error logout still clears locally")
	TestSupport.check(bool(flags["warning"]), "5xx logout raises auth_logout_warning")
	var state := await TestSupport.stub_state(self)
	TestSupport.check(int(state.get("last_logout_status", 0)) == 500, "stub logout answered 500")


func _test_unsafe_url_warns_without_network() -> void:
	await TestSupport.reset(self)
	var state_before := await TestSupport.stub_state(self)
	var requests_before := int(state_before.get("logout_requests", 0))
	var previous := OS.get_environment("DEATHDOKU_KEYCLOAK_BASE")
	OS.set_environment("DEATHDOKU_KEYCLOAK_BASE", "http://127.0.0.1:18180/bad path")
	_fake_session()
	var flags := {"warning": false}
	var warn_callback := _connect_flag("auth_logout_warning", flags, "warning")
	_api.call("logout")
	await TestSupport.wait(self, 0.4)
	_disconnect_flag("auth_logout_warning", warn_callback)
	OS.set_environment("DEATHDOKU_KEYCLOAK_BASE", previous)
	TestSupport.check(bool(flags["warning"]), "unsafe logout URL raises auth_logout_warning")
	var state_after := await TestSupport.stub_state(self)
	TestSupport.check(
		int(state_after.get("logout_requests", 0)) == requests_before,
		"unsafe logout URL never reaches the network"
	)


func _test_no_refresh_token_skips_network() -> void:
	await TestSupport.reset(self)
	_api.call("clear_session")
	_api.set("access_token", "stub-access-token")
	_api.set("_refresh_token", "")
	_api.set("_client_id", "stub-client")
	_api.set("_dev_session", false)
	var flags := {"warning": false}
	var warn_callback := _connect_flag("auth_logout_warning", flags, "warning")
	_api.call("logout")
	await TestSupport.wait(self, 0.4)
	_disconnect_flag("auth_logout_warning", warn_callback)
	var state := await TestSupport.stub_state(self)
	TestSupport.check(int(state.get("logout_requests", 0)) == 0, "no refresh token means no logout request")
	TestSupport.check(not bool(flags["warning"]), "no refresh token does not warn")
