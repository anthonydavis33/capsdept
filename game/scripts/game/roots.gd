extends Node2D
## Beetrice's roots: every other row or column of the room is marked, then bursts once.

const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const HALF := Vector2(13.5, 7.5) * 32.0  # the floor
const WARN := Color(1.0, 0.55, 0.1, 0.35)
const ROOT := Color(0.55, 0.12, 0.3)
const THORN := Color(0.85, 0.35, 0.55)
const SHOWN_AFTER := 0.3

var bands: Array[Rect2] = []
var _target: Node2D
var _damage: float
var _left: float  # until they burst
var _warning: float
var _burst := false


## Marked only for the last warning seconds.
func setup(target: Node2D, damage: float, upright: bool, offset: int, width: float, seconds: float, warning: float) -> void:
	_target = target
	_damage = damage
	_left = seconds
	_warning = warning
	var length := (HALF.x if upright else HALF.y) * 2.0
	var count := roundi(length / width)
	for i in range(offset, count, 2):
		var from := length * i / count
		var rect := Rect2(from, 0, length / count, HALF.y * 2.0) if upright else Rect2(0, from, HALF.x * 2.0, length / count)
		rect.position -= HALF
		bands.append(rect)


func _ready() -> void:
	add_to_group("shots")
	z_index = -1


func covers(spot: Vector2) -> bool:
	return bands.any(func(band: Rect2) -> bool: return band.has_point(to_local(spot)))


func _physics_process(delta: float) -> void:
	_left -= delta
	queue_redraw()
	if _left <= 0.0 and not _burst:
		_burst = true
		Feel.sound("explode", 1.2)
		if is_instance_valid(_target) and covers(_target.global_position):
			_target.take_hit(Hit.new(_damage))
	if _left <= -SHOWN_AFTER:
		queue_free()


func _draw() -> void:
	if _left > _warning:
		return
	if not _burst:
		var share := 1.0 - _left / _warning
		for band in bands:
			draw_rect(band, Color(WARN, WARN.a * (0.4 + 0.6 * share)))
		return
	var height := 26.0 * maxf(1.0 + _left / SHOWN_AFTER, 0.0) + 1.0
	for band in bands:
		draw_rect(band, Color(ROOT, 0.3))
		for x in range(int(band.position.x) + 12, int(band.end.x), 26):
			for y in range(int(band.position.y) + 20, int(band.end.y) + 4, 30):
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y), Vector2(x + 6, y), Vector2(x + 3, y - height)]), ROOT if (x + y) % 4 == 0 else THORN)
