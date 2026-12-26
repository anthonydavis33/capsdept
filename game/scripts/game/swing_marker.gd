extends Node2D
## The circle on the floor that shows where a swing lands.

var radius := 0.0:
	set(value):
		radius = value
		queue_redraw()
var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
