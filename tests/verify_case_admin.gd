extends SceneTree

const TestSupport = preload("res://tests/TestSupport.gd")
const LIBRARY_SCENE := "res://scenes/cases/CaseLibrary.tscn"

var _api: Node


func _initialize() -> void:
	await _run()


func _run() -> void:
	_api = root.get_node("APIService")
	_api.call("clear_session")
	await TestSupport.reset(self)
	await TestSupport.control(self, {"profile_fixture": "both"})
	_api.set("access_token", "stub-access-token")
	await _api.call("_fetch_current_user", false)
	var library: Node = load(LIBRARY_SCENE).instantiate()
	root.add_child(library)
	await process_frame
	TestSupport.check(not bool(library.get("_admin_button").visible), "case admin controls stay hidden for USER")

	await TestSupport.control(self, {"profile_fixture": "admin"})
	await _api.call("_fetch_current_user", false)
	library.call("_update_auth_controls")
	TestSupport.check(bool(library.get("_admin_button").visible), "case admin controls appear for ADMIN")
	library.call("_open_case_admin")
	var editor := library.get("_admin_editor") as TextEdit
	TestSupport.check(editor != null and library.get("_admin_window").visible, "admin window opens for an authorized session")
	if editor != null:
		editor.text = JSON.stringify({"title": "Caso de prueba", "category": "MISTERIO", "difficulty": "EASY"})
		library.call("_submit_admin_case")
	for _frame in 180:
		if str((library.get("_admin_status") as Label).text).begins_with("Caso publicado correctamente"):
			break
		await process_frame
	var state := await TestSupport.stub_state(self)
	var admin_requests: Array = []
	for request: Variant in state.get("requests", []):
		if request is Dictionary and request.get("path") == "/casos/admin/cases":
			admin_requests.append(request)
	TestSupport.check(admin_requests.size() == 1, "admin case JSON is posted to the protected cases endpoint")
	if not admin_requests.is_empty():
		TestSupport.check(
			admin_requests[0].get("body", {}).get("title") == "Caso de prueba",
			"admin case JSON payload is preserved"
		)
	TestSupport.check(
			str((library.get("_admin_status") as Label).text).begins_with("Caso publicado correctamente"),
			"admin window reports successful publication"
		)

	_api.call("clear_session")
	library.call("_on_logged_out")
	TestSupport.check(not bool(library.get("_admin_button").visible), "admin controls hide after logout")
	library.queue_free()
	await process_frame
	_api.call("clear_session")
	quit(TestSupport.finish("verify_case_admin"))
