extends Node2D
## Spines stuck in an enemy, from the Fish flavor. Falls off after a while.

const COLOR := Color(1.0, 0.8, 0.4)
const DARK := Color(0.4, 0.18, 0.08)

var count := 0
var _left := 0.0


func add_one(seconds: float) -> void:
	count += 1
	_left = seconds
	queue_redraw()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()


func _draw() -> void:
	for i in count:
		var way := Vector2.from_angle(-PI / 2.0 + (i - 0.5) * 0.9)
		var from := Vector2(0, -14) + way * 7.0
		var side := way.orthogonal()
		for part: Array in [[DARK, 3.5, 27.0], [COLOR, 2.0, 24.0]]:
			draw_colored_polygon([from - side * part[1], from + side * part[1], Vector2(0, -14) + way * part[2]], part[0])
