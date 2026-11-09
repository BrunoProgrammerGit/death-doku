extends Node

## M1 skeleton.
##
## Public surface extracted from the real call sites in GameBoard.gd,
## CaseLibrary.gd, UserProfile.gd, AuthModal.gd and UIManager.gd.
## Every method below is a stub: it emits api_error(0, "NOT_IMPLEMENTED")
## and logs a warning with its own name, so no screen waits forever.
## Real HTTPRequest implementation lands in M2-M6.

signal api_error(status_code: int, message: String)
signal offline_mode_changed(enabled: bool)

signal auth_login_succeeded(user: Dictionary)
signal auth_registered(user: Dictionary)

signal case_library_loaded(case_summaries: Array)
signal case_loaded(case_data: Dictionary)
signal case_validated(result: Dictionary)
signal case_hint_received(hint: Dictionary)

signal timed_match_created(match_data: Dictionary)
signal timed_match_finished(result: Dictionary)

signal versus_matches_loaded(matches: Array)
signal versus_match_created(match_data: Dictionary)
signal versus_match_joined(match_data: Dictionary)
signal versus_progress_received(progress: Dictionary)
signal versus_result_received(result: Dictionary)

signal profile_loaded(profile: Dictionary)
signal profile_stats_loaded(stats: Dictionary)
signal achievements_loaded(achievements: Array)
signal ranking_loaded(entries: Array)

var access_token: String = ""
var current_user_id: String = ""
var offline_mode: bool = false
var selected_case: Dictionary = {}
var selected_mode: String = "classic"


func load_case_library(_category: String = "", _difficulty: String = "") -> void:
	_not_implemented("load_case_library")


func load_case(_case_id: String) -> void:
	_not_implemented("load_case")


func validate_case(_case_id: String, _positions: Array) -> void:
	_not_implemented("validate_case")


func request_case_hint(_case_id: String, _level: int) -> void:
	_not_implemented("request_case_hint")


func load_current_user() -> void:
	_not_implemented("load_current_user")


func load_user_stats() -> void:
	_not_implemented("load_user_stats")


func load_user_achievements() -> void:
	_not_implemented("load_user_achievements")


func load_ranking(_limit: int = 10) -> void:
	_not_implemented("load_ranking")


func set_tutorial_completed(_completed: bool) -> void:
	_not_implemented("set_tutorial_completed")


func login(_email: String, _password: String) -> void:
	_not_implemented("login")


func register_user(
	_username: String, _email: String, _password: String, _avatar: String
) -> void:
	_not_implemented("register_user")


func start_timed_match(_case_id: String, _time_limit_seconds: int) -> void:
	_not_implemented("start_timed_match")


func finish_timed_match(_match_id: String, _payload: Dictionary) -> void:
	_not_implemented("finish_timed_match")


func create_versus_match(_case_id: String) -> void:
	_not_implemented("create_versus_match")


func join_versus_match(_match_id: String) -> void:
	_not_implemented("join_versus_match")


func load_open_versus_matches() -> void:
	_not_implemented("load_open_versus_matches")


func update_versus_progress(_match_id: String, _progress: float) -> void:
	_not_implemented("update_versus_progress")


func load_versus_progress(_match_id: String) -> void:
	_not_implemented("load_versus_progress")


func submit_versus_solution(_match_id: String, _payload: Dictionary) -> void:
	_not_implemented("submit_versus_solution")


func _not_implemented(method_name: String) -> void:
	push_warning("APIService.%s: NOT_IMPLEMENTED (M1 skeleton)" % method_name)
	api_error.emit(0, "NOT_IMPLEMENTED")
