extends Node2D
## The Queen cuts the floor like a cake. First she shows which slices, one lot after the other. Then
## she cuts them in that same order, so remember where it was safe.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const SHOWN := Color(1.0, 0.55, 0.1, 0.42)
const CUT := Color(0.85, 0.12, 0.35, 0.6)
const EDGE := Color(0.7, 0.1, 0.35, 0.9)
const FLOOR_HALF := Vector2(18.5, 9.5) * 32.0
const FAR := 1600.0
const CUT_SHOWN := 0.3
const DOT := 5.0
const DOTS_AT := -74.0
const DOT_BACK := Color(0.1, 0.03, 0.08, 0.8)
const DOT_ON := Color(1.0, 0.8, 0.3)

var steps: Array[int] = []  # the first safe slice of each
var _target: Node2D
var _damage: float
var _count: int
var _safe: int
var _shown: float  # seconds per step
var _pause: float
var _cut: float
var _over: Callable
var _time := 0.0
var _done := 0  # cuts so far
var _dots := Node2D.new()  # over everything, not on the floor


func setup(target: Node2D, damage: float, rules: Dictionary, order: Array[int], over: Callable) -> void:
	_target = target
	_damage = damage
	_count = int(rules.slices)
	_safe = int(rules.safe_slices)
	_shown = rules.shown_seconds
	_pause = rules.pause_seconds
	_cut = rules.cut_seconds
	steps = order
	_over = over
	z_index = -1


func _ready() -> void:
	material = SwingMarker.embers()
	add_to_group("shots")
	_dots.z_index = 3
	_dots.draw.connect(_draw_dots)
	add_child(_dots)


func shows_until() -> float:
	return steps.size() * _shown + _pause


## How far the Queen is with her cut, where `hits` is the moment the knife comes down, or -1 while
## she only shows the slices.
func cut_share(hits: float) -> float:
	var cuts := (_time - shows_until()) / _cut + hits
	return -1.0 if cuts < 0.0 else fmod(cuts, 1.0)


func is_safe(step: int, spot: Vector2) -> bool:
	var slice := int(fposmod((spot - global_position).angle(), TAU) / TAU * _count) % _count
	return posmod(slice - steps[step], _count) < _safe


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_dots.queue_redraw()
	if _done < steps.size() and _time >= shows_until() + _done * _cut:
		Feel.sound("heavy_hit", 1.1)
		if is_instance_valid(_target) and not is_safe(_done, _target.global_position):
			_target.take_hit(Hit.new(_damage))
		_done += 1
	elif _done >= steps.size() and _time >= shows_until() + (_done - 1) * _cut + CUT_SHOWN:
		queue_free()
		_over.call()


func _draw() -> void:
	var step := -1
	var color := SHOWN
	if _time < steps.size() * _shown:
		if fmod(_time, _shown) < _shown * 0.85:  # a blink between them
			step = int(_time / _shown)
	elif _done > 0 and _time - (shows_until() + (_done - 1) * _cut) < CUT_SHOWN:
		step = _done - 1
		color = CUT
	if step >= 0:
		for i in range(_safe, _count):
			_draw_slice((steps[step] + i) % _count, color)


## Over the Queen's head: how many there are, and which one this is.
func _draw_dots() -> void:
	var now := mini(int(_time / _shown) + 1, steps.size()) if _time < shows_until() - _pause else _done
	for i in steps.size():
		var spot := Vector2((i - (steps.size() - 1) / 2.0) * 16.0, DOTS_AT)
		_dots.draw_circle(spot, DOT + 2.0, DOT_BACK)
		_dots.draw_circle(spot, DOT, DOT_ON if i < now else Color(DOT_ON, 0.25))


func _draw_slice(i: int, color: Color) -> void:
	var points := PackedVector2Array([Vector2.ZERO])
	for corner in 4:
		points.append(Vector2.from_angle(TAU * (i + corner / 3.0) / _count) * FAR)
	var middle: Vector2 = to_local(_target.room_centre) if is_instance_valid(_target) else Vector2.ZERO
	var room := PackedVector2Array([middle - FLOOR_HALF, middle + Vector2(FLOOR_HALF.x, -FLOOR_HALF.y), middle + FLOOR_HALF, middle + Vector2(-FLOOR_HALF.x, FLOOR_HALF.y)])
	for part in Geometry2D.intersect_polygons(points, room):
		draw_colored_polygon(part, color)
		draw_polyline(part + PackedVector2Array([part[0]]), EDGE, 2.0)
