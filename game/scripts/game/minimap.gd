extends Control
## Rooms you've been in, and the doors you haven't taken yet. A way out shows once you've seen it.

const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const CELL := Vector2(26, 18)

var plan: FloorPlan
var here: Vector2i


func show_floor(floor_plan: FloorPlan, cell: Vector2i) -> void:
	plan = floor_plan
	here = cell
	queue_redraw()


func _draw() -> void:
	if plan == null:
		return
	for cell in plan.rooms:
		var room := plan.rooms[cell]
		var seen := room.visited or room.doors.any(func(side: Vector2i) -> bool: return plan.rooms[cell + side].visited)
		var box := Rect2(size / 2.0 + Vector2(cell - here) * CELL - CELL / 2.0, CELL).grow(-2.0)
		if not seen or not Rect2(Vector2.ZERO, size).encloses(box):
			continue
		if not room.visited:
			draw_rect(box, Color(0.45, 0.43, 0.5), false, 1.0)
			continue
		var is_exit := room.kind == FloorPlan.Kind.EXIT
		draw_rect(box, Color(0.97, 0.84, 0.29) if is_exit else Color(0.45, 0.43, 0.5))
		if cell == here:
			draw_rect(box.grow(-4.0), Color(0.3, 0.65, 1.0))
