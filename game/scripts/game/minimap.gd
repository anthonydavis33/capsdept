extends Control
## Rooms you've been in, and the doors you haven't taken yet. Safe rooms always show, but not the
## way there. Rooms with enemies have a red dot, and elite rooms are red all over. The small one
## stays centred on you and points at safe rooms that don't fit. The big one shows everything.

const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const PLAIN := Color(0.45, 0.43, 0.5)
const ELITE := Color(0.62, 0.2, 0.3)
const SAFE := Color(0.97, 0.84, 0.29)
const KITCHEN := Color(0.85, 0.55, 0.3)
const YOU := Color(0.3, 0.75, 1.0)
const ENEMIES := Color(1.0, 0.25, 0.2)
const BACK := Color(0.05, 0.05, 0.07, 0.93)
const TEXT := Color(0.9, 0.9, 0.9)
const LEGEND := [[YOU, "You"], [KITCHEN, "Kitchen"], [SAFE, "Safe room"], [ENEMIES, "Enemies"], [ELITE, "Elite room"]]

@export var big := false

var plan: FloorPlan
var here: Vector2i
var _cell := Vector2(26, 18)


func show_floor(floor_plan: FloorPlan, cell: Vector2i) -> void:
	plan = floor_plan
	here = cell
	queue_redraw()


func is_seen(cell: Vector2i) -> bool:
	var room := plan.rooms[cell]
	return room.visited or room.kind == FloorPlan.Kind.SAFE or room.doors.any(func(side: Vector2i) -> bool: return plan.rooms[cell + side].visited)


## Whether the map should warn about this room.
func has_enemies(cell: Vector2i) -> bool:
	return is_seen(cell) and not plan.rooms[cell].cleared


func _draw() -> void:
	if plan == null:
		return
	var middle := Vector2(here)
	if big:
		draw_rect(Rect2(Vector2.ZERO, size), BACK)
		var area := Rect2(Vector2.ZERO, Vector2.ZERO)
		for cell in plan.rooms:
			if is_seen(cell):
				area = area.expand(Vector2(cell))
		middle = area.get_center()
		var fit := minf((size.x - 60.0) / (area.size.x + 1.0) / 1.45, (size.y - 110.0) / (area.size.y + 1.0))
		_cell = Vector2(1.45, 1.0) * minf(fit, 70.0)
		_draw_legend()
	for cell in plan.rooms:
		if is_seen(cell):
			_draw_room(cell, size / 2.0 + (Vector2(cell) - middle) * _cell - Vector2(0, 20.0 if big else 0.0))


func _draw_room(cell: Vector2i, spot: Vector2) -> void:
	var room := plan.rooms[cell]
	var box := Rect2(spot - _cell / 2.0, _cell).grow(-_cell.y * 0.11)
	if not Rect2(Vector2.ZERO, size).encloses(box):
		if room.kind == FloorPlan.Kind.SAFE:
			draw_circle(spot.clamp(Vector2.ONE * 5.0, size - Vector2.ONE * 5.0), 4.0, SAFE)
		return
	if room.visited:
		for side in room.doors:
			if is_seen(cell + side):
				var out := Vector2(side) * _cell / 2.0
				draw_line(spot + out * 0.7, spot + out * 1.25, PLAIN, _cell.y * 0.2)
	var color := PLAIN
	if room.kind == FloorPlan.Kind.SAFE:
		color = SAFE
	elif room.kind == FloorPlan.Kind.KITCHEN:
		color = KITCHEN
	elif room.elite:
		color = ELITE
	draw_rect(box, color if room.visited else BACK)
	draw_rect(box, color, false, 2.0)
	if cell == here:
		draw_rect(box.grow(-_cell.y * 0.2), YOU)
	if not room.cleared:
		draw_circle(spot, _cell.y * 0.17, ENEMIES)
	if room.stew != null and not room.stew.parts.is_empty():
		draw_circle(spot + Vector2(_cell.x * 0.27, 0), _cell.y * 0.12, Color.WHITE)  # something is simmering


func _draw_legend() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(20, 30), "Map   (Tab to close)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT)
	var x := 20.0
	for entry: Array in LEGEND:
		draw_rect(Rect2(x, size.y - 30, 14, 14), entry[0])
		draw_string(font, Vector2(x + 20, size.y - 17), entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
		x += 32.0 + font.get_string_size(entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_circle(Vector2(x + 7, size.y - 23), 5.0, Color.WHITE)
	draw_string(font, Vector2(x + 20, size.y - 17), "Something is simmering", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
