extends SceneTree

## Static audit of every GDScript file against Godot's ClassDB.
##
## 1. Every .gd file must load as a GDScript (a parse error fails the audit).
## 2. Every `EngineClass.method(` call site must exist in ClassDB, so a renamed
##    or mistyped engine API fails before the UI tests run.
##
## Project classes (SafeText, AppConfig, autoloads, test helpers) are not in
## ClassDB and are skipped on purpose. `EngineClass.new(...)` only verifies the
## class exists.
##
## Run with:  powershell -File tests/run_all.ps1

const TestSupport = preload("res://tests/TestSupport.gd")
const ROOT := "res://"
const SKIP_DIRECTORIES := [".godot", ".git"]

var _call_sites := 0
var _classes: Dictionary = {}


func _initialize() -> void:
	_audit_directory(ROOT)
	_print_summary()
	var exit_code := TestSupport.finish("audit_classdb")
	quit(exit_code)


func _audit_directory(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		TestSupport.check(false, "cannot open directory %s" % path)
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if entry.begins_with("."):
			entry = directory.get_next()
			continue
		var entry_path := path.path_join(entry)
		if directory.current_is_dir():
			if not entry in SKIP_DIRECTORIES:
				_audit_directory(entry_path)
		elif entry.get_extension().to_lower() == "gd":
			_audit_script(entry_path)
		entry = directory.get_next()
	directory.list_dir_end()


func _audit_script(path: String) -> void:
	var resource := ResourceLoader.load(path)
	if not resource is GDScript:
		TestSupport.check(false, "loads as GDScript: %s" % path)
		return
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return
	var regex := RegEx.new()
	regex.compile("\\b([A-Z][A-Za-z0-9_]*)\\s*\\.\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*\\(")
	for match_result in regex.search_all(text):
		var class_name := match_result.get_string(1)
		var method_name := match_result.get_string(2)
		if not ClassDB.class_exists(class_name):
			continue
		_call_sites += 1
		_classes[class_name] = true
		if method_name == "new":
			continue
		var line := text.substr(0, match_result.get_start()).count("\n") + 1
		TestSupport.check(
			ClassDB.class_has_method(class_name, method_name),
			"%s:%d %s.%s exists in ClassDB" % [path, line, class_name, method_name]
		)


func _print_summary() -> void:
	print(
		"AUDIT ClassDB: %d call sites across %d engine classes"
		% [_call_sites, _classes.size()]
	)
