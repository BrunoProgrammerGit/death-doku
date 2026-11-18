extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")


func _initialize() -> void:
	await _run()


func _run() -> void:
	var api := root.get_node("APIService")
	await process_frame
	await TestSupport.reset(self)
	api.call("clear_session")
	api.set("access_token", "expired-access-token")
	api.set("_refresh_token", "stub-refresh-token")
	api.set("_client_id", "hopedoku-godot")
	api.set("_access_expires_at", Time.get_unix_time_from_system() + 600)
	api.set("_dev_session", false)
	await TestSupport.control(self, {"match_http_status_sequence": [401, 200]})

	var statuses: Array[Dictionary] = []
	api.match_saga_status_received.connect(
		func(data: Dictionary) -> void: statuses.append(data), CONNECT_ONE_SHOT
	)
	api.load_match_saga_status("refresh-match")
	await TestSupport.wait(self, 0.3)
	TestSupport.check(statuses.size() == 1, "401 refreshes the token and retries the protected request")
	TestSupport.check(api.access_token == "stub-access-token", "refresh response replaces the access token")
	TestSupport.check(api.get("_refresh_token") == "stub-refresh-token", "refresh token remains available")

	var state := await TestSupport.stub_state(self)
	var match_requests := 0
	var refresh_requests := 0
	for request: Variant in state.get("requests", []):
		if not request is Dictionary:
			continue
		var path := str(request.get("path", ""))
		if path == "/partidas/matches/refresh-match/saga":
			match_requests += 1
		if path.ends_with("/token"):
			refresh_requests += 1
	TestSupport.check(match_requests == 2, "protected request is retried exactly once")
	TestSupport.check(refresh_requests == 1, "one refresh request is sent for the 401")

	api.call("clear_session")
	var exit_code := TestSupport.finish("verify_refresh")
	quit(exit_code)
