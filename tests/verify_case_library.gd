extends SceneTree

## M4 checks use the real APIService HTTP implementation and local stub.
## The stub's four-card fixture mirrors the current seed summaries; detail,
## errors, delays and the 6x8 grid are controlled fixtures, never live data.

const TestSupport = preload("res://tests/TestSupport.gd")
const LIBRARY_SCENE := "res://scenes/cases/CaseLibrary.tscn"

var _api: Node


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	_set_test_session()
	await process_frame
	await _test_empty_library()
	await _test_four_and_variable_counts()
	await _test_filters_and_http_error()
	await _test_connection_error()
	await _test_out_of_order_responses()
	await _test_stale_error_is_ignored()
	await _test_selection_detail_and_board()
	await _test_hint_request_does_not_invalidate_other_requests()
	await _test_logout_discards_pending_list()
	_api.call("clear_session")
	var exit_code := TestSupport.finish("verify_case_library")
	quit(exit_code)


func _set_test_session() -> void:
	_api.call("clear_session")
	_api.set("access_token", "stub-access-token")
	_api.set("_refresh_token", "")
	_api.set("_access_expires_at", 0.0)
	_api.set("_client_id", "")
	_api.set("_dev_session", false)


func _spawn_library() -> Node:
	var library: Node = load(LIBRARY_SCENE).instantiate()
	root.add_child(library)
	await process_frame
	return library


func _drop(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	await process_frame


func _wait_library(library: Node, timeout_frames: int = 240) -> bool:
	for _frame in timeout_frames:
		var status := (library.get("_status") as Label).text
		if status != library.tr("CASES_LOADING"):
			return true
		await process_frame
	return false


func _case_requests() -> Array:
	var state := await TestSupport.stub_state(self)
	var requests: Variant = state.get("requests", [])
	var result: Array = []
	if requests is Array:
		for request: Variant in requests:
			if request is Dictionary and str(request.get("path", "")).begins_with("/casos/cases"):
				result.append(request)
	return result


func _wait_case_request_count(expected: int, timeout_frames: int = 120) -> bool:
	for _frame in timeout_frames:
		if (await _case_requests()).size() >= expected:
			return true
		await process_frame
	return false


func _wait_case_path(path: String, timeout_frames: int = 120) -> bool:
	for _frame in timeout_frames:
		for request: Dictionary in await _case_requests():
			if request.get("path") == path:
				return true
		await process_frame
	return false


func _case_row_title(library: Node, index: int) -> String:
	var list := library.get("_case_list") as VBoxContainer
	if list == null or index < 0 or index >= list.get_child_count():
		return ""
	var row := list.get_child(index) as VBoxContainer
	if row == null or row.get_child_count() == 0:
		return ""
	var details := row.get_child(0).get_child(0) as VBoxContainer
	if details == null or details.get_child_count() == 0:
		return ""
	return (details.get_child(0) as Label).text


func _test_empty_library() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"case_list_data": []})
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "empty list request completes")
	TestSupport.check((library.get("_case_list") as VBoxContainer).get_child_count() == 0, "empty response clears the case cards")
	TestSupport.check((library.get("_status") as Label).text == library.tr("CASES_EMPTY"), "empty response shows translated empty state")
	var requests := await _case_requests()
	TestSupport.check(requests.size() == 1 and requests[0].get("path") == "/casos/cases", "empty library uses GET /casos/cases")
	TestSupport.assert_no_forbidden_text(library, "empty library has no null or placeholder text")
	await _drop(library)


func _test_four_and_variable_counts() -> void:
	await TestSupport.reset(self)
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "four-case list request completes")
	var list := library.get("_case_list") as VBoxContainer
	TestSupport.check(list.get_child_count() == 4, "library renders the four current seed summaries")
	TestSupport.check(_case_row_title(library, 0) == "Muerte en la cocina", "first server title appears in the card")
	TestSupport.check(_case_row_title(library, 3) == "Misterio en el museo", "fourth server title appears in the card")
	TestSupport.assert_no_forbidden_text(library, "four-case library has no null or placeholder text")
	await _drop(library)

	await TestSupport.reset(self)
	var summaries: Array = (await TestSupport.stub_state(self)).get("case_list_data", [])
	summaries.append({"id": "case-5", "title": "Caso adicional 5", "category": "HOGAR", "difficulty": "EASY", "rows": 7, "columns": 4})
	summaries.append({"id": "case-6", "title": "Caso adicional 6", "category": "TRABAJO", "difficulty": "HARD", "rows": 4, "columns": 7})
	await TestSupport.control(self, {"case_list_data": summaries})
	library = await _spawn_library()
	TestSupport.check(await _wait_library(library), "variable-size list request completes")
	TestSupport.check((library.get("_case_list") as VBoxContainer).get_child_count() == 6, "library renders more than four cases without a cap")
	TestSupport.check(_case_row_title(library, 5) == "Caso adicional 6", "last additional case remains selectable")
	await _drop(library)


func _test_filters_and_http_error() -> void:
	await TestSupport.reset(self)
	var library := await _spawn_library()
	await _wait_library(library)
	var category := library.get("_category_filter") as OptionButton
	var difficulty := library.get("_difficulty_filter") as OptionButton
	category.select(1)
	category.item_selected.emit(1)
	difficulty.select(3)
	difficulty.item_selected.emit(3)
	TestSupport.check(await _wait_case_request_count(3), "category and difficulty changes issue list requests")
	var requests := await _case_requests()
	var filtered_query: Dictionary = requests.back().get("query", {}) if not requests.is_empty() else {}
	TestSupport.check(filtered_query.get("category", []) == ["HOGAR"], "category filter uses the backend HOGAR value")
	TestSupport.check(filtered_query.get("difficulty", []) == ["HARD"], "difficulty filter uses the backend HARD value")

	await TestSupport.control(self, {"case_list_responses": [{"status": 503, "data": {"message": "fake backend detail"}}]})
	category.item_selected.emit(1)
	TestSupport.check(await _wait_library(library), "HTTP error response completes")
	TestSupport.check((library.get("_status") as Label).text == library.tr("CASES_ERROR_SERVER"), "HTTP 5xx is presented as a translated server error")
	TestSupport.check(category.get_selected_id() == 1 and difficulty.get_selected_id() == 3, "failed filtering preserves both selections")
	TestSupport.check((library.get("_case_list") as VBoxContainer).get_child_count() == 4, "failed filter leaves the previous cards intact")
	TestSupport.assert_no_forbidden_text(library, "HTTP error state has no null or placeholder text")
	await _drop(library)


func _test_connection_error() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"case_list_responses": [{"disconnect": true}]})
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "connection failure completes")
	TestSupport.check((library.get("_status") as Label).text == library.tr("CASES_ERROR_CONNECTION"), "connection failure is understandable and translated")
	TestSupport.assert_no_forbidden_text(library, "connection error state has no null or placeholder text")
	await _drop(library)


func _test_out_of_order_responses() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {
		"case_list_responses": [{"delay_ms": 700, "data": [{"id": "old", "title": "Respuesta antigua", "category": "HOGAR", "difficulty": "EASY", "rows": 3, "columns": 3}]}]
	})
	var library := await _spawn_library()
	TestSupport.check(await _wait_case_request_count(1), "first delayed list request reaches the stub")
	await TestSupport.control(self, {
		"case_list_responses": [{"delay_ms": 30, "data": [{"id": "new", "title": "Respuesta reciente", "category": "HOGAR", "difficulty": "EASY", "rows": 3, "columns": 3}]}]
	})
	library.call("_load_filtered_cases")
	TestSupport.check(await _wait_library(library), "newest list response completes before old response")
	TestSupport.check(_case_row_title(library, 0) == "Respuesta reciente", "newer response wins when requests finish out of order")
	await TestSupport.wait(self, 0.8)
	TestSupport.check(_case_row_title(library, 0) == "Respuesta reciente", "late old list response cannot replace current cards")
	await _drop(library)


func _test_stale_error_is_ignored() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {
		"case_list_responses": [{"status": 503, "delay_ms": 600, "data": {"message": "stale failure"}}]
	})
	var errors := {"count": 0}
	var error_callback := func(_status: int, _message: String) -> void: errors["count"] += 1
	_api.api_error.connect(error_callback)
	var library := await _spawn_library()
	TestSupport.check(await _wait_case_request_count(1), "old failing list request reaches the stub")
	await TestSupport.control(self, {
		"case_list_responses": [{"data": [{"id": "latest", "title": "Lista actual", "category": "HOGAR", "difficulty": "EASY", "rows": 3, "columns": 3}]}]
	})
	library.call("_load_filtered_cases")
	await _wait_library(library)
	await TestSupport.wait(self, 0.7)
	TestSupport.check(errors["count"] == 0, "obsolete HTTP error does not emit api_error")
	TestSupport.check((library.get("_status") as Label).text == "1 %s" % library.tr("CASES_COUNT"), "obsolete error cannot overwrite the current success state")
	if _api.api_error.is_connected(error_callback):
		_api.api_error.disconnect(error_callback)
	await _drop(library)


func _test_selection_detail_and_board() -> void:
	await TestSupport.reset(self)
	var library := await _spawn_library()
	await _wait_library(library)
	var list := library.get("_case_list") as VBoxContainer
	var row := list.get_child(0) as VBoxContainer
	var content := row.get_child(0) as HBoxContainer
	var open_button := content.get_child(content.get_child_count() - 1) as Button
	open_button.pressed.emit()
	for _frame in 30:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == "res://scenes/board/GameBoard.tscn":
			break
	var board := current_scene
	TestSupport.check(board != null and board.scene_file_path == "res://scenes/board/GameBoard.tscn", "selecting a case navigates to GameBoard")
	TestSupport.check(str(_api.get("selected_case").get("id", "")) == "seed-home-1", "selection preserves the case ID")
	if board != null:
		for _frame in 240:
			await process_frame
			if (board.get("_status") as Label).text != board.tr("BOARD_LOADING_CASE"):
				break
		TestSupport.check((board.get("_grid") as GridContainer).columns == 8, "detail response sets rectangular board width")
		TestSupport.check((board.get("_grid") as GridContainer).get_child_count() == 48, "detail response renders all 6x8 cells")
		TestSupport.check(not _api.get("selected_case").has("solution"), "private solution is stripped before screens receive detail")
		TestSupport.check(not _api.get("selected_case").has("killerId"), "killer ID is never retained in selected public case")
		TestSupport.assert_no_forbidden_text(board, "rectangular board and absent optional fields render safe text")
		var detail_requests := await _case_requests()
		var detail_found := false
		for request: Dictionary in detail_requests:
			if request.get("path") == "/casos/cases/seed-home-1":
				detail_found = true
		TestSupport.check(detail_found, "GameBoard requests the selected case detail")
		_api.request_case_hint("seed-home-1", 1)
		for _frame in 120:
			await process_frame
			if (board.get("_status") as Label).text == "Ayuda de prueba":
				break
		TestSupport.check((board.get("_status") as Label).text == "Ayuda de prueba", "hint endpoint result reaches the existing board signal consumer")
		var hint_found := false
		for request: Dictionary in await _case_requests():
			if request.get("path") == "/casos/cases/seed-home-1/hints" and request.get("query", {}).get("level", []) == ["1"]:
				hint_found = true
		TestSupport.check(hint_found, "hint request uses the confirmed route and level query")
		await _drop(board)
	await _drop(library)


func _test_hint_request_does_not_invalidate_other_requests() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {
		"case_list_responses": [{"delay_ms": 250, "data": [{"id": "still-current", "title": "Lista conservada", "category": "HOGAR", "difficulty": "EASY", "rows": 3, "columns": 3}]}],
		"case_detail_response": {"delay_ms": 180}
	})
	var detail_received := {"value": false}
	var hint_received := {"value": false}
	var detail_callback := func(_case: Dictionary) -> void: detail_received["value"] = true
	var hint_callback := func(_hint: Dictionary) -> void: hint_received["value"] = true
	_api.case_loaded.connect(detail_callback)
	_api.case_hint_received.connect(hint_callback)
	var library := await _spawn_library()
	TestSupport.check(await _wait_case_request_count(1), "list request is pending while a hint is requested")
	_api.call("load_case", "seed-home-1")
	TestSupport.check(await _wait_case_path("/casos/cases/seed-home-1"), "detail request starts independently from the list")
	_api.call("request_case_hint", "seed-home-1", 1)
	for _frame in 180:
		if bool(detail_received["value"]) and bool(hint_received["value"]):
			break
		await process_frame
	TestSupport.check(await _wait_library(library), "hint request does not invalidate the pending list")
	TestSupport.check(_case_row_title(library, 0) == "Lista conservada", "list result remains current after hint request")
	TestSupport.check(bool(detail_received["value"]), "hint request does not invalidate the pending detail")
	TestSupport.check(bool(hint_received["value"]), "independent hint request emits its own result")
	if _api.case_loaded.is_connected(detail_callback):
		_api.case_loaded.disconnect(detail_callback)
	if _api.case_hint_received.is_connected(hint_callback):
		_api.case_hint_received.disconnect(hint_callback)
	await _drop(library)


func _test_logout_discards_pending_list() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {
		"case_list_responses": [{"delay_ms": 350, "data": [{"id": "private-old", "title": "Lista anterior", "category": "HOGAR", "difficulty": "EASY", "rows": 3, "columns": 3}]}]
	})
	var library := await _spawn_library()
	TestSupport.check(await _wait_case_request_count(1), "list request is pending before logout")
	_api.call("logout")
	await TestSupport.wait(self, 0.5)
	TestSupport.check((library.get("_case_list") as VBoxContainer).get_child_count() == 0, "logout discards pending list response")
	TestSupport.check((library.get("_status") as Label).text == library.tr("CASES_EMPTY"), "late response cannot undo the logged-out state")
	await _drop(library)
