extends Control

const GRID_LINE_COLOR := Color("#594A3B", 0.58)
const GRID_LINE_WIDTH := 1.0
const WALL_OUTLINE_COLOR := Color("#493323")
const WALL_FACE_COLOR := Color("#A87949")
const WALL_HIGHLIGHT_COLOR := Color("#E0B97E")
const WALL_LINE_WIDTH := 7.0
const WALL_FACE_WIDTH := 4.0

var wall_sides: Array[String] = []


func set_wall_sides(sides: Array[String]) -> void:
	wall_sides = sides.duplicate()
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), GRID_LINE_COLOR, false, GRID_LINE_WIDTH)
	for side: String in wall_sides:
		match side:
			"NORTH":
				_draw_pixel_wall(Vector2.ZERO, Vector2(size.x, 0), true)
			"EAST":
				_draw_pixel_wall(Vector2(size.x, 0), size, false)
			"SOUTH":
				_draw_pixel_wall(Vector2(0, size.y), size, true)
			"WEST":
				_draw_pixel_wall(Vector2.ZERO, Vector2(0, size.y), false)


func _draw_pixel_wall(start: Vector2, finish: Vector2, horizontal: bool) -> void:
	draw_line(start, finish, WALL_OUTLINE_COLOR, WALL_LINE_WIDTH, false)
	draw_line(start, finish, WALL_FACE_COLOR, WALL_FACE_WIDTH, false)
	var highlight_offset := Vector2(0, -1) if horizontal else Vector2(-1, 0)
	draw_line(
		start + highlight_offset,
		finish + highlight_offset,
		WALL_HIGHLIGHT_COLOR,
		1.0,
		false
	)
	var midpoint := (start + finish) / 2.0
	if horizontal:
		draw_rect(
			Rect2(Vector2(midpoint.x - 1, start.y - 3), Vector2(2, 7)),
			WALL_OUTLINE_COLOR
		)
		draw_rect(
			Rect2(Vector2(midpoint.x, start.y - 1), Vector2(1, 3)),
			WALL_HIGHLIGHT_COLOR
		)
	else:
		draw_rect(
			Rect2(Vector2(start.x - 3, midpoint.y - 1), Vector2(7, 2)),
			WALL_OUTLINE_COLOR
		)
		draw_rect(
			Rect2(Vector2(start.x - 1, midpoint.y), Vector2(3, 1)),
			WALL_HIGHLIGHT_COLOR
		)
