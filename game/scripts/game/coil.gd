extends Node2D
## The Cobra's tail around you: a ring with a gap that closes in. Get out through the gap, or dash
## through. Whoever is still inside at the end gets squeezed.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const Hit := preload("res://scripts/core/hit.gd")
const WARN := Color(1.0, 0.6, 0.1, 0.4)
const GAP := Color(0.25, 0.9, 0.35, 0.9)
const SCALES := Color(0.82, 0.16, 0.12)
const BELLY := Color(1.0, 0.72, 0.35)
const DARK := Color(0.22, 0.03, 0.06)
const LEAF := Color(0.3, 0.65, 0.2)
const BODY := 5.0  # how much of the player counts
const EVERY := 13.0  # pixels between scales

var gap := 0.0  # where its middle is, as an angle
var gap_size := 1.0  # radians
var turn := 0.0  # radians per second while it closes
var radius := 0.0
var _from := 0.0
var _to := 0.0
var _width := 10.0
var _shown := 1.0  # seconds before it's real
var _closes := 1.0
var _time := 0.0
var _target: Node2D
var _damage := 0.0
var _over: Callable  # (caught)


func setup(target: Node2D, damage: float, from: float, to: float, width: float, shown: float, closes: float, over: Callable) -> void:
	_target = target
	_damage = damage
	_from = from
	_to = to
	_width = width
	_shown = shown
	_closes = closes
	_over = over
	radius = from
	z_index = -1


func _ready() -> void:
	add_to_group("shots")


func is_real() -> bool:
	return _time >= _shown


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if not is_real():
		return
	z_index = 0
	gap += turn * delta
	radius = lerpf(_from, _to, minf((_time - _shown) / _closes, 1.0))
	if not is_instance_valid(_target):
		return
	var away := _target.global_position - global_position
	var in_gap := absf(angle_difference(gap, away.angle())) <= gap_size / 2.0
	if _time >= _shown + _closes:
		queue_free()
		_over.call(away.length() <= radius + _width)
	elif absf(away.length() - radius) <= _width / 2.0 + BODY and not in_gap:
		_target.take_hit(Hit.new(_damage))


func _draw() -> void:
	var start := gap + gap_size / 2.0
	var length := TAU - gap_size
	material = null if is_real() else SwingMarker.embers()
	if not is_real():
		draw_arc(Vector2.ZERO, radius, start, start + length, 72, WARN, _width)
		for side: float in [-0.5, 0.5]:
			draw_arc(Vector2.ZERO, radius + _width * side, start, start + length, 72, Color(WARN.darkened(0.6), 0.9), 2.0)
		draw_arc(Vector2.ZERO, radius, gap - gap_size / 2.0, gap + gap_size / 2.0, 16, GAP, 5.0)
		return
	var amount := maxi(int(radius * length / EVERY), 6)
	for i in amount + 1:
		var share := float(i) / amount
		var size := _width / 2.0 * lerpf(1.1, 0.45, share)  # thinner towards the tip
		var spot := Vector2.from_angle(start + length * share) * radius
		draw_circle(spot, size + 2.0, DARK)
	for i in amount + 1:
		var share := float(i) / amount
		var size := _width / 2.0 * lerpf(1.1, 0.45, share)
		var spot := Vector2.from_angle(start + length * share) * radius
		draw_circle(spot, size, SCALES if i % 4 != 3 else LEAF)
		draw_circle(spot - spot.normalized() * size * 0.45, size * 0.4, BELLY)
