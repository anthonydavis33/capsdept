extends Node2D
## Two claws that swing out from both sides and snap shut where they meet.

const COLOR := Color(1.0, 0.5, 0.3, 0.95)
const SIZE := 13.0
const SHOWN := 0.12

var _from: Vector2
var _spot: Vector2
var _bow: float
var _seconds: float
var _radius: float
var _pass: Callable  # (where), both claws every frame
var _snap: Callable  # (where)
var _time := 0.0
var _shut := false


func setup(from: Vector2, spot: Vector2, bow: float, seconds: float, radius: float, on_pass: Callable, on_snap: Callable) -> void:
	_from = from
	_spot = spot
	_bow = maxf(from.distance_to(spot) * bow, 40.0)
	_seconds = seconds
	_radius = radius
	_pass = on_pass
	_snap = on_snap
	z_index = 1


func _ready() -> void:
	add_to_group("shots")


func _claw(side: float) -> Vector2:
	var share := minf(_time / _seconds, 1.0)
	var out := _from.direction_to(_spot).orthogonal() * side * _bow * sin(share * PI)
	return _from.lerp(_spot, share) + out


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time < _seconds:
		_pass.call(_claw(1.0))
		_pass.call(_claw(-1.0))
	elif not _shut:
		_shut = true
		_snap.call(_spot)
	elif _time >= _seconds + SHOWN:
		queue_free()


func _draw() -> void:
	if _shut:
		draw_circle(_spot, _radius, Color(COLOR, 0.35))
	var ahead := _from.angle_to_point(_spot)
	for side: float in [1.0, -1.0]:
		var middle := _claw(side) + Vector2(0, -10)
		draw_arc(middle, SIZE, ahead - PI * 0.5, ahead + PI * 0.5, 10, COLOR, 6.0)
