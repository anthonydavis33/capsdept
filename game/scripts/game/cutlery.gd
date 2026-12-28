extends Node2D
## A prong of the Critic's fork or his knife: shows a lane that fills up, then comes down on it.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const WARN := Color(1.0, 0.6, 0.1, 0.22)
const FILL := Color(1.0, 0.3, 0.1, 0.35)
const ART := [preload("res://art/characters/prong.png"), preload("res://art/characters/knife.png")]  # by Kind
const REPEATS := 128.0  # pixels of it, and the rest is its tip
const SHOWN := 0.22
const BODY := 6.0  # how much of the player counts

const FIRE := Color(1.0, 0.45, 0.1, 0.5)
const EMBER := Color(1.0, 0.8, 0.25, 0.6)

enum Kind { PRONG, KNIFE }

var _target: Node2D
var _reach: float
var _radius: float
var _seconds: float
var _damage: float
var _kind: Kind
var _time := 0.0
var _landed := false
var _burn_seconds := 0.0
var _burn_damage := 0.0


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


## Leaves fire where it lands.
func burns(seconds: float, damage: float) -> void:
	_burn_seconds = seconds
	_burn_damage = damage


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
	if _time >= _seconds + SHOWN and _burn_seconds > 0.0:
		z_index = -1
		if is_instance_valid(_target) and covers(_target.global_position):
			_target.take_hit(Hit.new(_burn_damage).of("fire", true))
	if _time >= _seconds + SHOWN + _burn_seconds:
		queue_free()


func _draw() -> void:
	material = SwingMarker.embers() if not _landed or _time >= _seconds + SHOWN else null
	if not _landed:
		var done := _time / _seconds
		_draw_lane(-_radius, _radius, WARN)
		_draw_lane(-_radius * done, _radius * done, FILL)
		return
	if _time >= _seconds + SHOWN:
		var left := 1.0 - (_time - _seconds - SHOWN) / _burn_seconds
		var glow := _radius * (0.9 + 0.1 * sin(_time * 18.0))
		_draw_lane(-glow, glow, Color(FIRE, FIRE.a * (0.5 + 0.5 * left)))
		_draw_lane(-glow * 0.45, glow * 0.45, Color(EMBER, EMBER.a * (0.4 + 0.6 * left)))
		return
	var fade := 1.0 - (_time - _seconds) / SHOWN
	_draw_steel(_radius * (0.75 if _kind == Kind.PRONG else 0.9), Color(1, 1, 1, fade))


## The whole length of it, but only on the floor.
func _draw_lane(top: float, bottom: float, color: Color) -> void:
	for part in _on_floor(top, bottom, _reach):
		draw_colored_polygon(part, color)


func _on_floor(top: float, bottom: float, reach: float) -> Array[PackedVector2Array]:
	if bottom - top < 0.5 or not is_instance_valid(_target):
		return []
	var middle := to_local(_target.room_centre)
	var floor_corners := PackedVector2Array()
	var box: Rect2 = _target.room.floor_box
	for corner: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
		floor_corners.append(middle + corner.rotated(-rotation))
	var lane := PackedVector2Array([Vector2(0, top), Vector2(reach, top), Vector2(reach, bottom), Vector2(0, bottom)])
	return Geometry2D.intersect_polygons(lane, floor_corners)


## The same piece of steel over and over, and its tip where the floor ends.
func _draw_steel(half: float, color: Color) -> void:
	var picture: Texture2D = ART[_kind]
	var size := picture.get_size()
	var tip := size.x - REPEATS
	var ends := 0.0
	for part in _on_floor(-1.0, 1.0, _reach):
		for corner in part:
			ends = maxf(ends, corner.x)
	var x := ends - tip
	draw_texture_rect_region(picture, Rect2(x, -half, tip, half * 2.0), Rect2(REPEATS, 0, tip, size.y), color)
	for part in _on_floor(-1.0, 1.0, x):
		var starts := INF
		for corner in part:
			starts = minf(starts, corner.x)
		while x > starts:
			var piece := minf(REPEATS, x - starts)
			x -= piece
			draw_texture_rect_region(picture, Rect2(x, -half, piece, half * 2.0), Rect2(REPEATS - piece, 0, piece, size.y), color)
