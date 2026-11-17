extends SceneTree

## Parse every project script and check statically typed engine calls/properties
## against ClassDB. The property check also catches invalid assignments before
## a UI state happens to exercise them.

const TestSupport = preload("res://tests/TestSupport.gd")
const ROOT := "res://"
const SKIP_DIRECTORIES := [".godot", ".git", "out"]

var _call_sites := 0
var _property_sites := 0
var _classes: Dictionary = {}


func _initialize() -> void:
	await _run()


func _run() -> void:
	_audit_directory(ROOT)
	print("AUDIT ClassDB: %d method calls and %d property assignments across %d engine classes" % [_call_sites, _property_sites, _classes.size()])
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
			if entry not in SKIP_DIRECTORIES:
				_audit_directory(entry_path)
		elif entry.get_extension().to_lower() == "gd":
			_audit_script(entry_path)
		entry = directory.get_next()
	directory.list_dir_end()


func _audit_script(path: String) -> void:
	var resource := ResourceLoader.load(path)
	if not resource is GDScript or not (resource as GDScript).can_instantiate():
		TestSupport.check(false, "loads as GDScript: %s" % path)
		return
	var source := FileAccess.get_file_as_string(path)
	if source.is_empty():
		return
	var variable_types := _typed_engine_variables(source)
	var call_regex := RegEx.new()
	call_regex.compile("\\b([A-Z][A-Za-z0-9_]*)\\s*\\.\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*\\(")
	for call_match in call_regex.search_all(source):
		var engine_class := call_match.get_string(1)
		var method_name := call_match.get_string(2)
		if not ClassDB.class_exists(engine_class):
			continue
		_call_sites += 1
		_classes[engine_class] = true
		if method_name == "new":
			continue
		var line := source.substr(0, call_match.get_start()).count("\n") + 1
		TestSupport.check(
			ClassDB.class_has_method(engine_class, method_name),
			"%s:%d %s.%s exists in ClassDB" % [path, line, engine_class, method_name]
		)
	_audit_typed_properties(path, source, variable_types)


func _typed_engine_variables(source: String) -> Dictionary:
	var result := {}
	var declaration := RegEx.new()
	declaration.compile("\\bvar\\s+([A-Za-z_][A-Za-z0-9_]*)\\s*(?::\\s*([A-Z][A-Za-z0-9_]*)\\s*)?(?::=|=)\\s*([A-Z][A-Za-z0-9_]*)\\.new\\s*\\(")
	for found in declaration.search_all(source):
		var variable_name := found.get_string(1)
		var engine_class := found.get_string(2)
		if not ClassDB.class_exists(engine_class):
			engine_class = found.get_string(3)
		if ClassDB.class_exists(engine_class):
			result[variable_name] = engine_class
		else:
			# A custom GDScript class can reuse a local name previously assigned
			# to an engine object. Do not attribute its properties to that object.
			result.erase(variable_name)
	return result


func _audit_typed_properties(path: String, source: String, variable_types: Dictionary) -> void:
	var assignment := RegEx.new()
	assignment.compile("\\b([A-Za-z_][A-Za-z0-9_]*)\\s*\\.\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*=")
	for found in assignment.search_all(source):
		var variable_name := found.get_string(1)
		if not variable_types.has(variable_name):
			continue
		var engine_class: String = variable_types[variable_name]
		var property_name := found.get_string(2)
		var line := source.substr(0, found.get_start()).count("\n") + 1
		_property_sites += 1
		_classes[engine_class] = true
		var found_property := false
		for property: Dictionary in ClassDB.class_get_property_list(engine_class):
			if StringName(property.get("name", "")) == StringName(property_name):
				found_property = true
				break
		TestSupport.check(
			found_property,
			"%s:%d %s.%s exists in ClassDB" % [path, line, engine_class, property_name]
		)
