extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")

var _api: Node


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	await process_frame
	await TestSupport.reset(self)
	_api.access_token = "stub-access-token"
	TestSupport.check(not _api.has_method("validate_case"), "client cannot call the internal cases validation route directly")

	var positions: Array[Dictionary] = [
		{"characterId": "victim-1", "x": 0, "y": 0},
		{"characterId": "suspect-1", "x": 1, "y": 0},
	]
	var solution := {"positions": positions}
	var created: Array[Dictionary] = []
	var timed_result: Array[Dictionary] = []
	_api.timed_match_created.connect(func(data: Dictionary): created.append(data), CONNECT_ONE_SHOT)
	_api.timed_match_finished.connect(func(data: Dictionary): timed_result.append(data), CONNECT_ONE_SHOT)
	_api.start_timed_match("seed-home-1", 300)
	await TestSupport.wait(self, 0.1)
	TestSupport.check(created.size() == 1 and created[0].get("matchId") == "timed-match-stub", "timed creates a server match")
	_api.finish_timed_match("timed-match-stub", solution)
	await TestSupport.wait(self, 0.1)
	TestSupport.check(timed_result.size() == 1 and bool(timed_result[0].get("won", false)), "timed sends solution and emits result")
	var saga_status: Array[Dictionary] = []
	_api.match_saga_status_received.connect(func(data: Dictionary): saga_status.append(data), CONNECT_ONE_SHOT)
	_api.load_match_saga_status("timed-match-stub")
	await TestSupport.wait(self, 0.1)
	TestSupport.check(saga_status.size() == 1 and saga_status[0].get("status") == "PENDING", "match saga polling reports pending state")

	var open_matches: Array = []
	var versus_created: Array[Dictionary] = []
	var joined: Array[Dictionary] = []
	var cancelled: Array[Dictionary] = []
	var progress_received: Array[Dictionary] = []
	var versus_result: Array[Dictionary] = []
	_api.versus_matches_loaded.connect(func(data: Array): open_matches.append_array(data), CONNECT_ONE_SHOT)
	_api.versus_match_created.connect(func(data: Dictionary): versus_created.append(data), CONNECT_ONE_SHOT)
	_api.versus_match_joined.connect(func(data: Dictionary): joined.append(data), CONNECT_ONE_SHOT)
	_api.versus_match_cancelled.connect(func(data: Dictionary): cancelled.append(data), CONNECT_ONE_SHOT)
	_api.versus_progress_received.connect(func(data: Dictionary): progress_received.append(data), CONNECT_ONE_SHOT)
	_api.versus_result_received.connect(func(data: Dictionary): versus_result.append(data), CONNECT_ONE_SHOT)
	_api.load_open_versus_matches()
	await TestSupport.wait(self, 0.1)
	_api.create_versus_match()
	await TestSupport.wait(self, 0.1)
	_api.join_versus_match("versus-match-stub")
	await TestSupport.wait(self, 0.1)
	_api.update_versus_progress("versus-match-stub", 0.5)
	await TestSupport.wait(self, 0.1)
	_api.load_versus_progress("versus-match-stub")
	await TestSupport.wait(self, 0.1)
	_api.submit_versus_solution("versus-match-stub", solution)
	await TestSupport.wait(self, 0.1)
	_api.cancel_versus_match("versus-match-stub")
	await TestSupport.wait(self, 0.1)
	TestSupport.check(open_matches.is_empty(), "versus loads open match list")
	TestSupport.check(versus_created.size() == 1, "versus creates a match")
	TestSupport.check(joined.size() == 1, "versus joins a match")
	TestSupport.check(progress_received.size() == 1 and progress_received[0].get("rival") == 0.25, "versus reads progress")
	TestSupport.check(versus_result.size() == 1 and versus_result[0].get("winnerId") == "stub-user", "versus submits solution")
	TestSupport.check(cancelled.size() == 1 and cancelled[0].get("status") == "CANCELLED", "versus cancels a waiting room")

	var errors: Array[String] = []
	var error_statuses: Array[int] = []
	_api.api_error.connect(func(status: int, message: String):
		error_statuses.append(status)
		errors.append(message)
	)
	var duplicated_solution := {
		"positions": [
			{"characterId": "suspect-1", "x": 0, "y": 0},
			{"characterId": "suspect-1", "x": 1, "y": 0},
		]
	}
	_api.submit_versus_solution("versus-match-stub", duplicated_solution)
	await process_frame
	TestSupport.check(error_statuses.size() == 1 and error_statuses[0] == 400, "client rejects duplicate character positions")
	await TestSupport.control(self, {"match_http_status": 503})
	var unavailable_statuses: Array[int] = []
	var retry_calls: Array[bool] = []
	_api.versus_queue_active = true
	_api.backend_unavailable.emit(503)
	TestSupport.check(
		root.get_node("UIManager").get("_service_banner") == null,
		"the global service dialog does not cover the versus waiting panel"
	)
	_api.versus_queue_active = false
	_api.backend_unavailable.connect(
		func(status: int): unavailable_statuses.append(status)
	)
	_api.set_retry_action(func(): retry_calls.append(true))
	_api.create_versus_match()
	await TestSupport.wait(self, 0.1)
	TestSupport.check(errors.size() == 2 and error_statuses[1] == 503, "versus propagates service failures")
	var service_banner: Control = root.get_node("UIManager").get("_service_banner")
	TestSupport.check(
		unavailable_statuses == [503]
		and is_instance_valid(service_banner)
		and service_banner.name == "ServiceStatusBanner",
		"HTTP 5xx opens the reusable service status banner"
	)
	var retry_button: Button = root.get_node("UIManager").get("_service_retry_button")
	TestSupport.check(
		not retry_button.disabled,
		"service banner enables retry when a retry action is available"
	)
	_api.set_retry_action(func(): retry_calls.append(true))
	retry_button.pressed.emit()
	await process_frame
	TestSupport.check(
		retry_calls.size() == 1 and retry_button.disabled,
		"service banner invokes the retry action and prevents duplicate retries"
	)
	await TestSupport.control(self, {"match_http_status": 200})
	_api.create_versus_match()
	await TestSupport.wait(self, 0.1)
	TestSupport.check(
		root.get_node("UIManager").get("_service_banner") == null,
		"successful backend response clears the service banner"
	)

	var state := await TestSupport.stub_state(self)
	var requests: Array = state.get("requests", [])
	var has_timed_start := false
	var has_timed_finish := false
	var has_versus_progress_put := false
	var has_saga_status_get := false
	var has_versus_cancel_delete := false
	var versus_create_does_not_send_case := false
	for request: Variant in requests:
		if request is Dictionary:
			var path := str(request.get("path"))
			var method := str(request.get("method"))
			has_timed_start = has_timed_start or (path == "/partidas/matches/timed" and method == "POST")
			has_timed_finish = has_timed_finish or (path == "/partidas/matches/timed/timed-match-stub/finish" and method == "POST")
			has_versus_progress_put = has_versus_progress_put or (path == "/partidas/matches/versus/versus-match-stub/progress" and method == "PUT")
			has_saga_status_get = has_saga_status_get or (path == "/partidas/matches/timed-match-stub/saga" and method == "GET")
			has_versus_cancel_delete = has_versus_cancel_delete or (path == "/partidas/matches/versus/versus-match-stub" and method == "DELETE")
			if path == "/partidas/matches/versus" and method == "POST":
				versus_create_does_not_send_case = request.get("body", {}) == {}
	TestSupport.check(has_timed_start, "timed calls the backend route")
	TestSupport.check(has_timed_finish, "timed finish calls backend route")
	TestSupport.check(has_versus_progress_put, "versus progress uses PUT")
	TestSupport.check(has_saga_status_get, "match saga status uses the participant route")
	TestSupport.check(has_versus_cancel_delete, "versus cancellation uses the backend route")
	TestSupport.check(versus_create_does_not_send_case, "versus delegates case selection to the backend")

	var exit_code := TestSupport.finish("verify_timed_versus")
	quit(exit_code)
