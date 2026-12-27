extends Node2D
## The player's line of cream between two hits. Only shows it: attacks.gd does the rest.

const CREAM := Color(1.0, 0.97, 0.86)
const EDGE := Color(0.35, 0.65, 1.0)  # blue, so it isn't mistaken for a Macaron's

var _to: Vector2
var _width: float
var _seconds: float
var _time := 0.0


func setup(from: Vector2, to: Vector2, width: float, seconds: float) -> void:
	position = from
	_to = to - from
	_width = width
	_seconds = seconds


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= _seconds:
		queue_free()


func _draw() -> void:
	var size := _width * (1.0 - _time / _seconds)
	draw_line(Vector2.ZERO, _to, EDGE, size + 4.0)
	draw_line(Vector2.ZERO, _to, CREAM, size)
	draw_circle(Vector2.ZERO, size * 0.7, CREAM)
	draw_circle(_to, size * 0.7, CREAM)
