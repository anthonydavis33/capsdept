extends Node2D
## Spines stuck in an enemy, from the Fish flavor. Falls off after a while.

const COLOR := Color(1.0, 0.8, 0.4)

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
		draw_line(Vector2(0, -14) + way * 8.0, Vector2(0, -14) + way * 24.0, COLOR, 3.0)
