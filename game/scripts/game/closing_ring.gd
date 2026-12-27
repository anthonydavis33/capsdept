extends Node2D
## The player's coil: a burning ring that closes in on its middle, then does something there.

var _radius: float
var _seconds: float
var _then: Callable
var _time := 0.0


func setup(spot: Vector2, radius: float, seconds: float, then: Callable) -> void:
	position = spot
	_radius = radius
	_seconds = seconds
	_then = then


func _ready() -> void:
	add_to_group("shots")
	z_index = -1


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= _seconds:
		queue_free()
		_then.call()


func _draw() -> void:
	var share := minf(_time / _seconds, 1.0)
	var radius := _radius * lerpf(1.0, 0.25, share)
	var turn := share * 5.0
	draw_arc(Vector2.ZERO, radius, turn, turn + TAU * 0.92, 40, Color(0.1, 0.2, 0.5, 0.7), 9.0)
	draw_arc(Vector2.ZERO, radius, turn, turn + TAU * 0.92, 40, Color(0.3, 0.7, 1.0, 0.9), 5.0)
