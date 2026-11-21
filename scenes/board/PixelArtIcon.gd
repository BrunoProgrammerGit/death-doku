class_name DeathDokuPixelArtIcon
extends Control

const OUTLINE := Color("#3D3025")
const GOLD := Color("#C18B47")
const HIGHLIGHT := Color("#F7E5BC")
const GLASS := Color("#9BBFC2")
const SKIN := Color("#E6B883")
const SHIRT := Color("#657C83")

var kind: String = "clue"


func _ready() -> void:
	custom_minimum_size = Vector2(20, 20)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	match kind:
		"person":
			_draw_person()
		"footprint":
			_draw_footprint()
		"folder":
			_draw_folder()
		"warning":
			_draw_warning()
		_:
			_draw_magnifier()


func _draw_magnifier() -> void:
	draw_rect(Rect2(6, 2, 8, 2), OUTLINE)
	draw_rect(Rect2(4, 4, 2, 8), OUTLINE)
	draw_rect(Rect2(14, 4, 2, 8), OUTLINE)
	draw_rect(Rect2(6, 12, 8, 2), OUTLINE)
	draw_rect(Rect2(6, 4, 8, 8), GLASS)
	draw_rect(Rect2(7, 5, 3, 2), HIGHLIGHT)
	draw_rect(Rect2(12, 12, 2, 2), OUTLINE)
	draw_rect(Rect2(14, 14, 2, 2), GOLD)
	draw_rect(Rect2(16, 16, 2, 2), OUTLINE)


func _draw_person() -> void:
	draw_rect(Rect2(7, 2, 8, 7), OUTLINE)
	draw_rect(Rect2(9, 4, 5, 5), SKIN)
	draw_rect(Rect2(8, 3, 7, 2), GOLD)
	draw_rect(Rect2(5, 10, 12, 8), OUTLINE)
	draw_rect(Rect2(7, 11, 8, 7), SHIRT)
	draw_rect(Rect2(8, 12, 2, 2), HIGHLIGHT)
	draw_rect(Rect2(4, 16, 2, 2), GOLD)
	draw_rect(Rect2(16, 16, 2, 2), GOLD)


func _draw_footprint() -> void:
	draw_rect(Rect2(5, 10, 6, 8), OUTLINE)
	draw_rect(Rect2(6, 11, 4, 6), GOLD)
	draw_rect(Rect2(6, 6, 2, 3), OUTLINE)
	draw_rect(Rect2(9, 7, 2, 3), OUTLINE)
	draw_rect(Rect2(12, 3, 6, 8), OUTLINE)
	draw_rect(Rect2(13, 4, 4, 6), GOLD)
	draw_rect(Rect2(13, 1, 2, 2), OUTLINE)
	draw_rect(Rect2(16, 2, 2, 2), OUTLINE)
	draw_rect(Rect2(7, 12, 2, 3), HIGHLIGHT)


func _draw_folder() -> void:
	draw_rect(Rect2(2, 5, 16, 12), OUTLINE)
	draw_rect(Rect2(4, 7, 12, 8), GOLD)
	draw_rect(Rect2(3, 3, 7, 4), OUTLINE)
	draw_rect(Rect2(5, 5, 4, 1), HIGHLIGHT)
	draw_rect(Rect2(5, 9, 10, 2), HIGHLIGHT)


func _draw_warning() -> void:
	draw_rect(Rect2(8, 1, 4, 2), OUTLINE)
	draw_rect(Rect2(6, 3, 8, 2), OUTLINE)
	draw_rect(Rect2(4, 5, 12, 2), OUTLINE)
	draw_rect(Rect2(2, 7, 16, 2), OUTLINE)
	draw_rect(Rect2(1, 9, 18, 8), OUTLINE)
	draw_rect(Rect2(4, 9, 12, 6), Color("#E6C792"))
	draw_rect(Rect2(8, 10, 4, 5), OUTLINE)
	draw_rect(Rect2(8, 16, 4, 2), OUTLINE)
