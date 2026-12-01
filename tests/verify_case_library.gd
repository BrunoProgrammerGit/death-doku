extends SceneTree

## M4 checks use the real APIService HTTP implementation and local stub.
## The stub's four-card fixture mirrors the current seed summaries; detail,
## errors, delays and the 6x8 grid are controlled fixtures, never live data.

const TestSupport = preload("res://tests/TestSupport.gd")
const OfflineDemoCase = preload("res://data/OfflineDemoCase.gd")
const LIBRARY_SCENE := "res://scenes/cases/CaseLibrary.tscn"

var _api: Node


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	_set_test_session()
	await process_frame
	await _test_mode_selection_color()
	await _test_empty_library()
	await _test_four_and_variable_counts()
	await _test_filters_and_http_error()
	await _test_connection_error()
	await _test_out_of_order_responses()
	await _test_stale_error_is_ignored()
	await _test_selection_detail_and_board()
	await _test_local_demo_case_404()
	await _test_tutorial_button_opens_local_demo()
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


func _contains_button_text(node: Node, expected_text: String) -> bool:
	if node is Button and (node as Button).text == expected_text:
		return true
	for child: Node in node.get_children():
		if _contains_button_text(child, expected_text):
			return true
	return false


func _find_button(node: Node, expected_text: String) -> Button:
	if node is Button and (node as Button).text == expected_text:
		return node as Button
	for child: Node in node.get_children():
		var found := _find_button(child, expected_text)
		if found != null:
			return found
	return null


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
	var list := library.get("_case_list") as GridContainer
	if list == null or index < 0 or index >= list.get_child_count():
		return ""
	var title := list.get_child(index).find_child("CaseTitle", true, false) as Label
	return title.text if title != null else ""


func _test_mode_selection_color() -> void:
	await TestSupport.reset(self)
	_api.set("selected_mode", "classic")
	var library := await _spawn_library()
	var buttons: Dictionary = library.get("_mode_buttons")
	var classic := buttons.get("classic") as Button
	var timed := buttons.get("timed") as Button
	var versus := buttons.get("versus") as Button
	TestSupport.check(
		classic.toggle_mode and timed.toggle_mode and versus.toggle_mode
		and classic.button_pressed and not timed.button_pressed and not versus.button_pressed
		and classic.get_theme_stylebox("pressed") != classic.get_theme_stylebox("normal"),
		"classic starts with a persistent selected color"
	)
	library.call("_set_mode", "timed")
	TestSupport.check(
		not classic.button_pressed and timed.button_pressed and not versus.button_pressed,
		"switching to timed moves the selected color"
	)
	_api.set("selected_mode", "versus")
	library.call("_update_mode_buttons")
	TestSupport.check(
		not classic.button_pressed and not timed.button_pressed and versus.button_pressed,
		"versus is highlighted when it is the active mode"
	)
	_api.set("selected_mode", "classic")
	await _drop(library)


func _test_empty_library() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"case_list_data": []})
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "empty list request completes")
	TestSupport.check(
		(library.get("_case_list") as GridContainer).get_child_count() == 0,
		"empty server response does not create a local demo card"
	)
	var library_theme := library.theme as Theme
	var case_list := library.get("_case_list") as GridContainer
	var demo_row: PanelContainer
	if case_list != null and case_list.get_child_count() > 0:
		demo_row = case_list.get_child(0) as PanelContainer
	TestSupport.check(
		library_theme != null
			and library_theme.default_font != null
			and library_theme.default_font.resource_path == "res://assets/fonts/PixelifySans.ttf"
			and library.get_node_or_null("PixelUiBackground") is TextureRect
			and case_list.get_child_count() == 0
			and demo_row == null,
		"empty case library does not list the local tutorial case"
	)
	TestSupport.check(
		_contains_button_text(library, library.tr("UI_TUTORIAL")),
		"tutorial button remains available when the case list is empty"
	)
	var case_scroll := library.get("_case_scroll") as ScrollContainer
	case_scroll.size = Vector2(680, 400)
	library.call("_update_case_grid_columns")
	var one_column := case_list.columns == 1
	case_scroll.size = Vector2(900, 400)
	library.call("_update_case_grid_columns")
	var two_columns := case_list.columns == 2
	case_scroll.size = Vector2(1200, 400)
	library.call("_update_case_grid_columns")
	TestSupport.check(
		one_column and two_columns and case_list.columns == 3,
		"case cards reflow from one to three columns with available width"
	)
	TestSupport.check(
		(library.get("_status") as Label).text == library.tr("CASES_EMPTY"),
		"empty server response reports an empty case list"
	)
	var requests := await _case_requests()
	TestSupport.check(requests.size() == 1 and requests[0].get("path") == "/casos/cases", "empty library uses GET /casos/cases")
	TestSupport.assert_no_forbidden_text(library, "empty library has no null or placeholder text")
	await _drop(library)


func _test_four_and_variable_counts() -> void:
	await TestSupport.reset(self)
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "four-case list request completes")
	var list := library.get("_case_list") as GridContainer
	TestSupport.check(list.get_child_count() == 4, "library renders server cases without adding the local tutorial")
	TestSupport.check(_case_row_title(library, 0) == "Muerte en la cocina", "first server title appears in the card")
	TestSupport.check(_case_row_title(library, 3) == "Misterio en el museo", "fourth server title appears in the card")
	var demo_title := str(OfflineDemoCase.load_summary().get("title", ""))
	var demo_listed := false
	for index in list.get_child_count():
		if _case_row_title(library, index) == demo_title:
			demo_listed = true
			break
	TestSupport.check(not demo_listed, "local tutorial case is absent from server cards")
	TestSupport.assert_no_forbidden_text(library, "four-case library has no null or placeholder text")
	await _drop(library)

	await TestSupport.reset(self)
	var summaries: Array = (await TestSupport.stub_state(self)).get("case_list_data", [])
	summaries.append({"id": "case-5", "title": "Caso adicional 5", "category": "HOGAR", "difficulty": "EASY", "rows": 7, "columns": 4})
	summaries.append({"id": "case-6", "title": "Caso adicional 6", "category": "TRABAJO", "difficulty": "HARD", "rows": 4, "columns": 7})
	await TestSupport.control(self, {"case_list_data": summaries})
	library = await _spawn_library()
	TestSupport.check(await _wait_library(library), "variable-size list request completes")
	TestSupport.check((library.get("_case_list") as GridContainer).get_child_count() == 6, "library renders all additional server cases without a local tutorial row")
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
	var filtered_query: Dictionary = {}
	for _frame in 120:
		for request: Dictionary in await _case_requests():
			var query: Dictionary = request.get("query", {})
			if query.get("category", []) == ["HOGAR"] and query.get("difficulty", []) == ["HARD"]:
				filtered_query = query
				break
		if not filtered_query.is_empty():
			break
		await process_frame
	TestSupport.check(not filtered_query.is_empty(), "category and difficulty changes issue a combined filtered request")
	TestSupport.check(filtered_query.get("category", []) == ["HOGAR"], "category filter uses the backend HOGAR value")
	TestSupport.check(filtered_query.get("difficulty", []) == ["HARD"], "difficulty filter uses the backend HARD value")

	await TestSupport.control(self, {"case_list_responses": [{"status": 503, "data": {"message": "fake backend detail"}}]})
	category.item_selected.emit(1)
	TestSupport.check(await _wait_library(library), "HTTP error response completes")
	TestSupport.check((library.get("_status") as Label).text == library.tr("CASES_ERROR_SERVER"), "HTTP 5xx is presented as a translated server error")
	TestSupport.check(category.get_selected_id() == 1 and difficulty.get_selected_id() == 3, "failed filtering preserves both selections")
	TestSupport.check((library.get("_case_list") as GridContainer).get_child_count() == 4, "failed filter leaves the previous cards intact")
	TestSupport.assert_no_forbidden_text(library, "HTTP error state has no null or placeholder text")
	await _drop(library)


func _test_connection_error() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"case_list_responses": [{"disconnect": true}]})
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "connection failure completes")
	TestSupport.check(
		(library.get("_status") as Label).text == library.tr("CASES_ERROR_CONNECTION"),
		"connection failure is reported without injecting the local tutorial into the list"
	)
	TestSupport.check(
		(library.get("_case_list") as GridContainer).get_child_count() == 0
		and _contains_button_text(library, library.tr("UI_TUTORIAL")),
		"connection failure leaves the tutorial button available and the case list empty"
	)
	var requests := await _case_requests()
	TestSupport.check(requests.size() == 1, "offline fallback keeps the backend library request")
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
	var list := library.get("_case_list") as GridContainer
	var row := list.get_child(0) as PanelContainer
	var open_button := row.find_child("OpenCase", true, false) as Button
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
		TestSupport.check(
			not _api.get("selected_case").has("is_tutorial_mode")
			and not _api.get("selected_case").has("localTutorial")
			and not _api.get("selected_case").has("offlineDemo")
			and not board.call("_is_local_tutorial"),
			"remote case payload cannot select local tutorial validation"
		)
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


func _test_local_demo_case_404() -> void:
	await TestSupport.reset(self)
	await TestSupport.control(self, {"case_detail_response": {"status": 404, "data": {"message": "not_found"}}})
	var previous_mode := str(_api.get("selected_mode"))
	var previous_case: Dictionary = _api.get("selected_case")
	_api.set("selected_mode", "practice")
	_api.set("selected_case", OfflineDemoCase.load_summary())
	var board: Node = load("res://scenes/board/GameBoard.tscn").instantiate()
	root.add_child(board)
	for _frame in 240:
		if board.get("_rendered_case_id") == OfflineDemoCase.CASE_ID:
			break
		await process_frame
	await process_frame
	var grid := board.get("_grid") as GridContainer
	TestSupport.check(
		board.get("_rendered_case_id") == OfflineDemoCase.CASE_ID
		and grid != null
		and grid.get_child_count() == 25,
		"local demo opens from the library even when the backend has no detail document"
	)
	var requests: Array = (await TestSupport.stub_state(self)).get("requests", [])
	var detail_requested := false
	for request: Variant in requests:
		if request is Dictionary and request.get("path") == "/casos/cases/%s" % OfflineDemoCase.CASE_ID:
			detail_requested = true
	TestSupport.check(detail_requested, "opening local demo preserves the backend detail request")
	await _drop(board)
	_api.set("selected_mode", previous_mode)
	_api.set("selected_case", previous_case)


func _test_tutorial_button_opens_local_demo() -> void:
	await TestSupport.reset(self)
	var library := await _spawn_library()
	TestSupport.check(await _wait_library(library), "library loads before opening the tutorial")
	var tutorial_button := _find_button(library, library.tr("UI_TUTORIAL"))
	TestSupport.check(tutorial_button != null, "case library exposes a dedicated Tutorial button")
	if tutorial_button != null:
		tutorial_button.pressed.emit()
	var board: Node
	for _frame in 240:
		if current_scene != null and current_scene.scene_file_path == "res://scenes/board/GameBoard.tscn":
			board = current_scene
		if board != null and board.get("_rendered_case_id") == OfflineDemoCase.CASE_ID:
			break
		await process_frame
	var tutorial: CanvasLayer
	if board != null:
		for _frame in 240:
			tutorial = board.get_node_or_null("TutorialOverlay") as CanvasLayer
			if tutorial != null:
				break
			await process_frame
	TestSupport.check(
		board != null
		and board.get("_rendered_case_id") == OfflineDemoCase.CASE_ID
		and (board.get("_grid") as GridContainer).get_child_count() == 25
		and bool(_api.get("selected_case").get("offlineDemo", false))
		and _api.get("selected_mode") == "practice",
		"Tutorial button opens the full local practice case directly"
	)
	TestSupport.check(
		tutorial != null
		and (tutorial.get("_step_label") as Label).text == board.tr("TUTORIAL_STEP") + " 1/7",
		"opening the tutorial button starts the guided steps on the board"
	)
	var detail_requested := false
	for request: Dictionary in await _case_requests():
		if request.get("path") == "/casos/cases/%s" % OfflineDemoCase.CASE_ID:
			detail_requested = true
	TestSupport.check(not detail_requested, "tutorial opens the bundled case without requiring a network detail request")
	if board != null:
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
	TestSupport.check((library.get("_case_list") as GridContainer).get_child_count() == 0, "logout discards pending list response")
	TestSupport.check((library.get("_status") as Label).text == library.tr("CASES_EMPTY"), "late response cannot undo the logged-out state")
	await _drop(library)
