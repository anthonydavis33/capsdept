extends Node2D
## Shows a way with corners on the floor.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")

var points := PackedVector2Array():
	set(value):
		points = value
		queue_redraw()
var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
var width := 10.0


func _ready() -> void:
	add_to_group("shots")  # cleared along with them
	z_index = -1
	material = SwingMarker.embers()


func _draw() -> void:
	var way := PackedVector2Array()
	for point in points:
		way.append(to_local(point))
	if way.size() > 1:
		draw_polyline(way, color, width)
