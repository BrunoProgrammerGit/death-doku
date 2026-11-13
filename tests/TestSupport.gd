extends RefCounted

## Shared helpers for the permanent headless suite.
##
## The tests run with `--headless --script`, so the autoloads exist in the
## scene tree but they are not reachable through their global names from the
## test script. Scripts fetch them with root.get_node("APIService").
## No real token, secret or credential is used anywhere: every value below is a
## deliberate stub literal served by tests/stub_http.py.

const STUB_DEFAULT_BASE := "http://127.0.0.1:18180"
const FORBIDDEN_TEXT := ["null", "<null>", "NOT_IMPLEMENTED"]

static var checks: int = 0
static var failures: int = 0


static func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		print("FAILED: ", label)


static func finish(suite: String) -> int:
	print("SUMMARY %s: %d checks, %d failures" % [suite, checks, failures])
	if failures == 0:
		print("SUITE OK: ", suite)
		return 0
	print("SUITE FAILED: ", suite)
	return 1


static func stub_base() -> String:
	var value := OS.get_environment("DEATHDOKU_TEST_STUB_BASE").strip_edges()
	return value if not value.is_empty() else STUB_DEFAULT_BASE


static func request(
	tree: SceneTree, method: int, url: String, body: Variant = null
) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 8.0
	tree.root.add_child(http)
	var headers := PackedStringArray(["Accept: application/json"])
	var payload := ""
	if body != null:
		payload = JSON.stringify(body)
		headers.append("Content-Type: application/json")
	var error := http.request(url, headers, method, payload)
	if error != OK:
		http.queue_free()
		return {"status": 0, "data": null, "error": "request_failed"}
	var completed: Array = await http.request_completed
	http.queue_free()
	var data: Variant = null
	var raw: PackedByteArray = completed[3]
	if not raw.is_empty():
		data = JSON.parse_string(raw.get_string_from_utf8())
	return {"status": int(completed[1]), "data": data, "error": ""}


static func reset(tree: SceneTree) -> void:
	await request(tree, HTTPClient.METHOD_POST, stub_base() + "/__reset", {})


static func control(tree: SceneTree, values: Dictionary) -> void:
	await request(tree, HTTPClient.METHOD_POST, stub_base() + "/__control", values)


static func stub_state(tree: SceneTree) -> Dictionary:
	var response := await request(tree, HTTPClient.METHOD_GET, stub_base() + "/__state")
	var data: Variant = response.get("data")
	return data if data is Dictionary else {}


static func last_put(tree: SceneTree) -> Dictionary:
	var state := await stub_state(tree)
	var value: Variant = state.get("last_put")
	return value if value is Dictionary else {}


static func wait(tree: SceneTree, seconds: float) -> void:
	await tree.create_timer(seconds).timeout


static func has_forbidden_text(value: String) -> bool:
	var lowered := value.to_lower()
	for needle in FORBIDDEN_TEXT:
		if lowered.contains(needle):
			return true
	return false


static func collect_texts(node: Node, out: Array[String]) -> void:
	if node is Control:
		out.append((node as Control).tooltip_text)
	if node is Label:
		out.append((node as Label).text)
	elif node is OptionButton:
		out.append((node as OptionButton).text)
		for index in (node as OptionButton).item_count:
			out.append((node as OptionButton).get_item_text(index))
	elif node is Button:
		out.append((node as Button).text)
	elif node is LineEdit:
		out.append((node as LineEdit).text)
		out.append((node as LineEdit).placeholder_text)
	elif node is RichTextLabel:
		out.append((node as RichTextLabel).text)
	elif node is TextEdit:
		out.append((node as TextEdit).text)
		out.append((node as TextEdit).placeholder_text)
	elif node is CheckBox:
		out.append((node as CheckBox).text)
	elif node is CheckButton:
		out.append((node as CheckButton).text)
	elif node is MenuButton:
		out.append((node as MenuButton).text)
	elif node is AcceptDialog:
		out.append((node as AcceptDialog).dialog_text)
		out.append((node as Window).title)
	elif node is Window:
		out.append((node as Window).title)
	elif node is PopupMenu:
		for index in (node as PopupMenu).item_count:
			out.append((node as PopupMenu).get_item_text(index))
	for child in node.get_children():
		collect_texts(child, out)


static func assert_no_forbidden_text(node: Node, label: String) -> void:
	var texts: Array[String] = []
	collect_texts(node, texts)
	var offending := ""
	for value in texts:
		if has_forbidden_text(value):
			offending = value
			break
	check(
		offending.is_empty(),
		"%s (offending text: %s)" % [label, offending if not offending.is_empty() else "none"]
	)
