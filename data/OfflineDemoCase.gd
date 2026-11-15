extends RefCounted

const CASE_ID := "offline-demo-case"
const DOCUMENT_PATH := "res://data/offline_demo_case.json"


static func load_document() -> Dictionary:
	if not FileAccess.file_exists(DOCUMENT_PATH):
		push_error("Offline demo case document is missing: %s" % DOCUMENT_PATH)
		return {}
	var file := FileAccess.open(DOCUMENT_PATH, FileAccess.READ)
	if file == null:
		push_error("Offline demo case document could not be opened: %s" % DOCUMENT_PATH)
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		push_error(
			"Offline demo case document is invalid at line %d: %s"
			% [parser.get_error_line(), parser.get_error_message()]
		)
		return {}
	if not parser.data is Dictionary:
		push_error("Offline demo case document must contain a JSON object.")
		return {}
	var document: Dictionary = parser.data
	if str(document.get("id", "")) != CASE_ID:
		push_error("Offline demo case document has an unexpected id.")
		return {}
	return document


static func load_summary() -> Dictionary:
	var document := load_document()
	if document.is_empty():
		return {}
	return {
		"id": document.get("id", ""),
		"title": document.get("title", ""),
		"category": document.get("category", ""),
		"difficulty": document.get("difficulty", ""),
		"requiredLevel": document.get("requiredLevel", 1),
		"rows": document.get("rows", 0),
		"columns": document.get("columns", 0),
		"offlineDemo": true
	}
