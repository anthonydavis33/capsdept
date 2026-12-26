extends Node2D
## A prong of the Critic's fork or his knife: shows a lane that fills up, then comes down on it.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const WARN := Color(1.0, 0.6, 0.1, 0.22)
const FILL := Color(1.0, 0.3, 0.1, 0.35)
const STEEL := Color(0.86, 0.9, 0.95)
const SHADE := Color(0.45, 0.5, 0.6)
const SHOWN := 0.22
const FLOOR_HALF := Vector2(13.5, 7.5) * 32.0
const BODY := 6.0  # how much of the player counts

enum Kind { PRONG, KNIFE }

var _target: Node2D
var _reach: float
var _radius: float
var _seconds: float
var _damage: float
var _kind: Kind
var _time := 0.0
var _landed := false


func setup(target: Node2D, from: Vector2, way: Vector2, reach: float, radius: float, seconds: float, damage: float, what: Kind) -> void:
	_target = target
	position = from
	rotation = way.angle()
	_reach = reach
	_radius = radius
	_seconds = seconds
	_damage = damage
	_kind = what
	z_index = -1


func _ready() -> void:
	add_to_group("shots")


func covers(spot: Vector2) -> bool:
	var there := to_local(spot)
	return there.x >= -BODY and there.x <= _reach + BODY and absf(there.y) <= _radius + BODY


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= _seconds and not _landed:
		_landed = true
		z_index = 1
		Feel.sound("heavy_hit" if _kind == Kind.PRONG else "swing", 0.7)
		if is_instance_valid(_target) and covers(_target.global_position):
			_target.take_hit(Hit.new(_damage))
	if _time >= _seconds + SHOWN:
		queue_free()


func _draw() -> void:
	if not _landed:
		var done := _time / _seconds
		_draw_lane(-_radius, _radius, WARN)
		_draw_lane(-_radius * done, _radius * done, FILL)
		return
	var fade := 1.0 - (_time - _seconds) / SHOWN
	var steel := Color(STEEL, fade)
	var half := _radius * (0.75 if _kind == Kind.PRONG else 0.9)
	_draw_lane(-half, half, steel)
	_draw_lane(half * 0.35, half, Color(SHADE, fade))


## The whole length of it, but only on the floor.
func _draw_lane(top: float, bottom: float, color: Color) -> void:
	if bottom - top < 0.5 or not is_instance_valid(_target):
		return
	var middle := to_local(_target.room_centre)
	var floor_corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		floor_corners.append(middle + (corner * FLOOR_HALF).rotated(-rotation))
	var lane := PackedVector2Array([Vector2(0, top), Vector2(_reach, top), Vector2(_reach, bottom), Vector2(0, bottom)])
	for part in Geometry2D.intersect_polygons(lane, floor_corners):
		draw_colored_polygon(part, color)
