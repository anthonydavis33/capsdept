extends Node2D
## Beetrice's roots: every other row or column of the room is marked, then bursts once.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const HALF := Vector2(18.5, 9.5) * 32.0  # the floor
const WARN := Color(1.0, 0.55, 0.1, 0.35)
const ROOT := Color(0.55, 0.12, 0.3, 0.35)
const SHOWN_AFTER := 0.3
const RISE := 0.06  # seconds
const ART := preload("res://art/effects/roots.png")  # a few roots side by side
const KINDS := 4
const GAP := Vector2(36, 34)  # between two roots
const STAGGER := 0.22  # of the gap, so they don't stand in lines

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
	material = SwingMarker.embers()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func covers(spot: Vector2) -> bool:
	return bands.any(func(band: Rect2) -> bool: return band.has_point(to_local(spot)))


func _physics_process(delta: float) -> void:
	_left -= delta
	queue_redraw()
	if _left <= 0.0 and not _burst:
		_burst = true
		material = null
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
	# Up at once, then slowly back down. Only what is above the ground is drawn.
	var out := -_left
	var share := minf(out / RISE, 1.0) if out < SHOWN_AFTER / 2.0 else maxf(2.0 * (1.0 - out / SHOWN_AFTER), 0.0)
	var size := Vector2(ART.get_width() / KINDS, roundf(ART.get_height() * share))
	for band in bands:
		draw_rect(band, ROOT)
		_draw_roots(band, size)


## Every foot is inside the band. Tips stick out a little at the top.
func _draw_roots(band: Rect2, size: Vector2) -> void:
	var across := floori(band.size.x / GAP.x)
	var down := maxi(roundi(band.size.y / GAP.y), 1)
	for y in range(down - 1, -1, -1):  # those behind first
		var aside := 0.5 + (STAGGER if y % 2 == 0 else -STAGGER)
		for x in across:
			var pick := posmod(x * 7 + y * 5 + int(band.position.x), KINDS)
			var foot := Vector2(band.position.x + band.size.x * (x + aside) / across, band.end.y - 2.0 - y * GAP.y)
			draw_texture_rect_region(ART, Rect2((foot - Vector2(size.x / 2.0, size.y)).round(), size), Rect2(pick * size.x, 0, size.x, size.y))
