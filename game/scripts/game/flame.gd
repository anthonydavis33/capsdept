extends Node2D
## A patch of burning floor, or anything else on it that hurts you. Small and harmless at first, so you see it coming.

const Hit := preload("res://scripts/core/hit.gd")
const OUTSIDE := Color(1.0, 0.35, 0.08, 0.75)
const INSIDE := Color(1.0, 0.8, 0.3, 0.85)
const FADE_SECONDS := 0.4

var outside := OUTSIDE
var inside := INSIDE
var _target: Node2D
var _damage: float
var _radius: float
var _grows: float
var _left: float
var _time := 0.0


## Call before adding the flame to the tree.
func setup(target: Node2D, damage: float, radius: float, grows: float, seconds: float) -> void:
	_target = target
	_damage = damage
	_radius = radius
	_grows = grows
	_left = seconds
	z_index = -1


func _ready() -> void:
	add_to_group("shots")


func go_out() -> void:
	_left = minf(_left, FADE_SECONDS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if _time >= _grows and _left > FADE_SECONDS and is_instance_valid(_target):
		if global_position.distance_to(_target.global_position) <= _radius:
			_target.take_hit(Hit.new(_damage))


func _draw() -> void:
	var size := _radius * minf(minf(0.35 + 0.65 * _time / _grows, 1.0), _left / FADE_SECONDS)
	size *= 1.0 + 0.08 * sin(_time * 17.0 + position.x)
	draw_circle(Vector2.ZERO, size, outside)
	if _time >= _grows:
		draw_circle(Vector2(0, 2), size * 0.55, inside)
