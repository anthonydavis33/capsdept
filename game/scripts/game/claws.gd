extends Node2D
## Two claws that swing out from both sides and snap shut where they meet.

const Feel := preload("res://scripts/game/feel.gd")
const CLAW := preload("res://art/effects/claw.png")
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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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
		Feel.effect("spark", self, _spot - position + Vector2(0, -10), Color(1.0, 0.75, 0.5), 0.0, _radius / 20.0)
		_snap.call(_spot)
	elif _time >= _seconds + SHOWN:
		queue_free()


## They open on the way, and close at the end.
func _draw() -> void:
	var ahead := _from.angle_to_point(_spot)
	var wide := 0.25 + 0.75 * sin(minf(_time / _seconds, 1.0) * PI)
	for side: float in [1.0, -1.0]:
		draw_set_transform(_claw(side) + Vector2(0, -10) + Vector2.from_angle(ahead).orthogonal() * side * 6.0, ahead - side * 0.5 * wide, Vector2(1.0, side) * clampf(_radius / 26.0, 0.9, 1.7))
		draw_texture(CLAW, -CLAW.get_size() * Vector2(0.75, 0.5))
	draw_set_transform(Vector2.ZERO)
