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
	_api.classic_match_id = ""
	var created: Array[Dictionary] = []
	_api.classic_match_created.connect(func(data: Dictionary): created.append(data), CONNECT_ONE_SHOT)
	_api.start_classic_match("seed-home-1")
	await TestSupport.wait(self, 0.1)
	TestSupport.check(created.size() == 1, "classic emits match creation")
	TestSupport.check(
		_api.classic_match_id == "classic-match-stub",
		"classic stores the server matchId"
	)

	var positions: Array[Dictionary] = [
		{"characterId": "victim-1", "x": 0, "y": 0},
		{"characterId": "suspect-1", "x": 1, "y": 0},
	]
	var results: Array[Dictionary] = []
	_api.classic_attempt_finished.connect(func(data: Dictionary): results.append(data))
	var attempt_id: String = _api.submit_classic_attempt(
		_api.classic_match_id, positions
	)
	await TestSupport.wait(self, 0.1)
	TestSupport.check(
		attempt_id.length() == 36 and attempt_id.count("-") == 4,
		"classic generates a UUID attemptId"
	)
	TestSupport.check(results.size() == 1 and not bool(results[0].get("valid", true)), "classic keeps an incorrect attempt open")

	_api.submit_classic_attempt(_api.classic_match_id, positions, attempt_id)
	await TestSupport.wait(self, 0.1)
	var state := await TestSupport.stub_state(self)
	var requests: Array = state.get("requests", [])
	var classic_requests: Array = []
	for request: Variant in requests:
		if request is Dictionary and request.get("path") == "/partidas/matches/classic/classic-match-stub/attempts":
			classic_requests.append(request)
	TestSupport.check(classic_requests.size() == 2, "classic sends both attempts")
	TestSupport.check(
		classic_requests[0].get("body", {}).get("attemptId")
		== classic_requests[1].get("body", {}).get("attemptId"),
		"retry reuses the same attemptId"
	)
	TestSupport.check(
		classic_requests[0].get("body", {}).get("positions", []).size() == 2
		and classic_requests[0].get("body", {}).get("positions", [])[0].get("characterId") == "victim-1"
		and int(classic_requests[0].get("body", {}).get("positions", [])[1].get("x", -1)) == 1,
		"classic sends the board positions"
	)
	var exit_code := TestSupport.finish("verify_classic")
	quit(exit_code)
