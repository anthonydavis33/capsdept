extends Node2D
## Shows on the floor where an attack lands: a circle, a lane or the directions of a ring of shots.

const SPOKE_LENGTH := 34.0
const SPOKE_WIDTH := 5.0
const EDGE := 2.0  # a darker line around it, so it shows on any floor

var radius := 0.0:
	set(value):
		radius = value
		queue_redraw()
var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
var lane := 0.0:  # length to the right, as wide as the circle
	set(value):
		lane = value
		queue_redraw()
var spokes := 0:
	set(value):
		spokes = value
		queue_redraw()

var fan := TAU:  # the spokes only cover this much, around the right
	set(value):
		fan = value
		queue_redraw()


func _draw() -> void:
	var edge := Color(color.darkened(0.6), minf(color.a * 3.0, 0.9))
	if lane > 0.0:
		draw_rect(Rect2(0.0, -radius, lane, radius * 2.0), color)
		draw_rect(Rect2(0.0, -radius, lane, radius * 2.0), edge, false, EDGE)
		return
	draw_circle(Vector2.ZERO, radius, color)
	if radius > EDGE:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, edge, EDGE)
	for i in spokes:
		var direction := Vector2.from_angle(TAU * i / spokes if fan >= TAU else fan * (i / (spokes - 1.0) - 0.5))
		draw_line(direction * radius, direction * (radius + SPOKE_LENGTH), color, SPOKE_WIDTH)
