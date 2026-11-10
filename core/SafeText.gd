class_name SafeText
extends RefCounted

## Display helpers for values that come from JSON/API responses.
##
## A JSON null arrives as Variant null; `str(null)` renders "<null>" and a
## missing key can be shadowed by an explicit null. Every screen must call these
## helpers before putting a response field into a Label, LineEdit or tooltip.

const INVALID_TEXT_VALUES := ["null", "<null>"]


static func text(value: Variant, fallback: String = "") -> String:
	var candidate := ""
	if value is String:
		candidate = (value as String).strip_edges()
	elif value is StringName:
		candidate = String(value).strip_edges()
	if candidate.is_empty() or candidate.to_lower() in INVALID_TEXT_VALUES:
		return fallback
	return candidate


## For values that are not necessarily strings (numbers, booleans). Anything
## that is not a primitive or a non-empty string becomes the fallback.
static func display(value: Variant, fallback: String = "") -> String:
	if value == null:
		return fallback
	if value is String or value is StringName:
		return text(value, fallback)
	if value is bool:
		return "true" if bool(value) else "false"
	if value is int:
		return str(int(value))
	if value is float:
		return str(float(value))
	return fallback


static func integer(value: Variant, fallback: int = 0) -> int:
	if value is int:
		return int(value)
	if value is float and is_finite(float(value)):
		return int(value)
	if value is String and (value as String).strip_edges().is_valid_int():
		return (value as String).strip_edges().to_int()
	return fallback


static func number(value: Variant, fallback: float = 0.0) -> float:
	if value is int:
		return float(value)
	if value is float and is_finite(float(value)):
		return float(value)
	if value is String:
		var candidate := (value as String).strip_edges()
		if candidate.is_valid_float():
			return candidate.to_float()
	return fallback
