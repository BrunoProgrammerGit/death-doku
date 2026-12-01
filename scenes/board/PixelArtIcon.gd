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
		"achievement_trophy":
			_draw_achievement_trophy()
		"achievement_star":
			_draw_achievement_star()
		"achievement_bulb":
			_draw_achievement_bulb()
		"achievement_brain":
			_draw_achievement_brain()
		"achievement_medal":
			_draw_achievement_medal()
		"achievement_expert":
			_draw_achievement_expert()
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


func _draw_achievement_trophy() -> void:
	draw_rect(Rect2(6, 3, 8, 2), OUTLINE)
	draw_rect(Rect2(8, 5, 4, 7), GOLD)
	draw_rect(Rect2(7, 5, 6, 2), HIGHLIGHT)
	draw_rect(Rect2(4, 5, 3, 2), OUTLINE)
	draw_rect(Rect2(13, 5, 3, 2), OUTLINE)
	draw_rect(Rect2(4, 7, 2, 4), OUTLINE)
	draw_rect(Rect2(14, 7, 2, 4), OUTLINE)
	draw_rect(Rect2(5, 9, 3, 2), GOLD)
	draw_rect(Rect2(12, 9, 3, 2), GOLD)
	draw_rect(Rect2(9, 12, 2, 3), OUTLINE)
	draw_rect(Rect2(6, 15, 8, 2), OUTLINE)
	draw_rect(Rect2(7, 14, 6, 2), GOLD)
	draw_rect(Rect2(5, 17, 10, 2), OUTLINE)


func _draw_achievement_star() -> void:
	draw_rect(Rect2(8, 1, 4, 3), OUTLINE)
	draw_rect(Rect2(6, 4, 8, 3), OUTLINE)
	draw_rect(Rect2(2, 7, 16, 4), OUTLINE)
	draw_rect(Rect2(4, 11, 12, 3), OUTLINE)
	draw_rect(Rect2(6, 14, 8, 3), OUTLINE)
	draw_rect(Rect2(7, 4, 6, 8), GOLD)
	draw_rect(Rect2(4, 8, 12, 2), GOLD)
	draw_rect(Rect2(6, 10, 8, 3), GOLD)
	draw_rect(Rect2(7, 6, 3, 3), HIGHLIGHT)
	draw_rect(Rect2(7, 14, 3, 3), GOLD.darkened(0.18))
	draw_rect(Rect2(12, 13, 2, 3), GOLD.darkened(0.18))


func _draw_achievement_bulb() -> void:
	draw_rect(Rect2(7, 2, 6, 2), OUTLINE)
	draw_rect(Rect2(5, 4, 10, 2), OUTLINE)
	draw_rect(Rect2(4, 6, 12, 5), OUTLINE)
	draw_rect(Rect2(6, 11, 8, 2), OUTLINE)
	draw_rect(Rect2(7, 5, 6, 6), Color("#F1C75B"))
	draw_rect(Rect2(6, 7, 2, 3), HIGHLIGHT)
	draw_rect(Rect2(7, 13, 6, 2), OUTLINE)
	draw_rect(Rect2(8, 15, 4, 2), OUTLINE)
	draw_rect(Rect2(8, 17, 4, 2), GOLD)
	draw_rect(Rect2(2, 5, 2, 2), GOLD)
	draw_rect(Rect2(16, 5, 2, 2), GOLD)
	draw_rect(Rect2(9, 0, 2, 2), GOLD)


func _draw_achievement_brain() -> void:
	var pink := Color("#D8898E")
	draw_rect(Rect2(6, 3, 4, 2), OUTLINE)
	draw_rect(Rect2(11, 3, 4, 2), OUTLINE)
	draw_rect(Rect2(4, 5, 12, 3), OUTLINE)
	draw_rect(Rect2(3, 8, 14, 5), OUTLINE)
	draw_rect(Rect2(5, 13, 10, 3), OUTLINE)
	draw_rect(Rect2(6, 5, 4, 5), pink)
	draw_rect(Rect2(11, 5, 4, 5), pink.lightened(0.12))
	draw_rect(Rect2(5, 9, 5, 3), pink)
	draw_rect(Rect2(11, 9, 4, 3), pink.darkened(0.08))
	draw_rect(Rect2(7, 13, 6, 2), pink)
	draw_rect(Rect2(9, 5, 2, 9), OUTLINE)
	draw_rect(Rect2(6, 7, 2, 2), HIGHLIGHT)
	draw_rect(Rect2(12, 10, 2, 2), HIGHLIGHT)


func _draw_achievement_medal() -> void:
	draw_rect(Rect2(5, 2, 4, 6), Color("#5D87B7"))
	draw_rect(Rect2(11, 2, 4, 6), Color("#B9483F"))
	draw_rect(Rect2(4, 7, 12, 2), OUTLINE)
	draw_rect(Rect2(3, 9, 14, 6), OUTLINE)
	draw_rect(Rect2(5, 8, 10, 6), GOLD)
	draw_rect(Rect2(7, 10, 6, 2), HIGHLIGHT)
	draw_rect(Rect2(8, 15, 4, 2), OUTLINE)
	draw_rect(Rect2(6, 17, 8, 2), OUTLINE)


func _draw_achievement_expert() -> void:
	_draw_achievement_star()
	for point in [Vector2(9, 0), Vector2(9, 18), Vector2(0, 9), Vector2(18, 9)]:
		draw_rect(Rect2(point.x, point.y, 2, 2), HIGHLIGHT)
