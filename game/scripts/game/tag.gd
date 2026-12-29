extends Node2D
## Something on a fighter that you should see: honey, melting cheese, slices of tart, or a hit that is
## still on its way. Each look is there once, and `count` is how many of it there are.

const RED := Color(0.93, 0.16, 0.25)
const CREAM := Color(1.0, 0.95, 0.85)
const CRUST := Color(0.82, 0.55, 0.28)
const DARK := Color(0.2, 0.09, 0.06)
const HONEY := Color(1.0, 0.72, 0.2)
const CHEESE := Color(1.0, 0.8, 0.25)
const COCOA := Color(0.42, 0.22, 0.13)
const MIDDLE := Vector2(0, -16)

var look: String
var count := 0
var _left := INF
var _seconds := INF
var _time := 0.0


## The one with this look, which is new if there was none.
static func on(who: Node2D, what: String) -> Node2D:
	var tag: Node2D = of(who, what)
	if tag == null:
		tag = (load("res://scripts/game/tag.gd") as GDScript).new()
		tag.look = what
		tag.z_index = -1 if what == "toast" else 2
		who.add_child(tag)
	return tag


static func of(who: Node2D, what: String) -> Node2D:
	for node in who.get_children():
		if node.get_script() != null and node.get_script().resource_path == "res://scripts/game/tag.gd" and node.look == what and not node.is_queued_for_deletion():
			return node
	return null


func lasts(seconds: float) -> void:
	_seconds = seconds
	_left = seconds


func _process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	match look:
		"slice":
			for i in count:
				var spot := Vector2((i % 5 - (mini(count, 5) - 1) / 2.0) * 13.0, -62.0 - 13.0 * (i / 5))
				draw_colored_polygon([spot + Vector2(-7, -6), spot + Vector2(7, -6), spot + Vector2(0, 8)], DARK)
				draw_colored_polygon([spot + Vector2(-5, -3), spot + Vector2(5, -3), spot + Vector2(0, 6)], RED)
				draw_rect(Rect2(spot + Vector2(-5, -5), Vector2(10, 3)), CREAM)
		"honey", "cheese":
			var paint := HONEY if look == "honey" else CHEESE
			for i in 4:
				var x := -12.0 + 8.0 * i
				var long := 7.0 + 5.0 * sin(_time * 3.0 + i * 1.9)
				draw_line(Vector2(x, -32), Vector2(x, -32 + long), paint.darkened(0.55), 6.0)
				draw_line(Vector2(x, -32), Vector2(x, -32 + long), paint, 3.5)
			draw_line(Vector2(-14, -32), Vector2(14, -32), paint, 4.0)
		"toast":
			draw_rect(Rect2(-24, 4, 48, 10), DARK)
			draw_rect(Rect2(-22, 5, 44, 7), CRUST)
			draw_rect(Rect2(-22, 5, 44, 2), CREAM)
		"mole":
			var spot := MIDDLE + Vector2(0, -44)
			draw_circle(spot, 10.0, DARK)
			draw_circle(spot, 8.0, COCOA)
			draw_arc(spot, 8.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(1.0 - _left / _seconds, 0.0, 1.0), 24, HONEY, 3.0)
