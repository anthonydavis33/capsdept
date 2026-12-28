extends "res://scripts/game/usable.gd"
## Where the threads between the three chefs meet, on the kitchen floor. Opens the web of passives.
## The thread of the chef you play is the bright one, and beads run along it when there is
## something to learn.

const LIGHT := preload("res://art/effects/light.png")
const GLOW := Color(0.55, 0.95, 0.8)
const PALE := Color(0.85, 0.95, 0.9)
const CHEFS := {"button": "Button", "portobello": "Portobello", "enoki": "Enoki"}
const STEP := 14.0  # pixels
const BEADS := 5
const FEET := Vector2(0, 8)

signal opened

var _time := 0.0
var _ways: Dictionary[String, PackedVector2Array] = {}


func _ready() -> void:
	z_index = -2
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for chef: String in CHEFS:
		var there: Node2D = get_parent().get_node_or_null(CHEFS[chef])
		if there != null:
			_ways[chef] = _thread(there.position + FEET - position, rng)


## Wanders a little, like a root.
func _thread(to: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array()
	var side := to.orthogonal().normalized()
	var count := ceili(to.length() / STEP)
	var bend := rng.randf_range(-16.0, 16.0)
	for i in count + 1:
		var share := float(i) / count
		points.append((to * share + side * (sin(share * PI) * bend + sin(share * 19.0) * 4.0 + rng.randf_range(-2.0, 2.0)) * minf(share * 6.0, 1.0)).round())
	return points


func prompt() -> String:
	var left := run.points_left()
	return "E: the web%s" % ("" if left <= 0 else " (%d to learn)" % left)


func use() -> String:
	opened.emit()
	return ""


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if run == null:
		return
	var is_waiting := run.points_left() > 0
	var pulse := 0.5 + 0.5 * sin(_time * 2.4)
	for chef: String in _ways:
		var mine := chef == run.chef
		var strength := 0.75 if mine else 0.3
		draw_polyline(_ways[chef], Color(0.1, 0.06, 0.08, 0.5), 5.0)
		draw_polyline(_ways[chef], Color(GLOW if mine else PALE, strength), 2.0)
		if mine and is_waiting:
			for i in BEADS:
				var share := fmod(_time * 0.22 + float(i) / BEADS, 1.0)
				draw_circle(_ways[chef][int((1.0 - share) * (_ways[chef].size() - 1))], 3.0, Color(GLOW, sin(share * PI)))
	var glow := 34.0 + (8.0 * pulse if is_waiting else 0.0)
	draw_texture_rect(LIGHT, Rect2(-glow, -glow, glow * 2.0, glow * 2.0), false, Color(GLOW, 0.75 if is_waiting else 0.4))
	# The knot itself: threads crossing each other.
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0 + 0.3)
		var bent := PackedVector2Array([way * 20.0 * Vector2(1.0, 0.7), way.rotated(0.8) * 11.0, way.rotated(2.2) * 5.0, way.rotated(3.6) * 13.0 * Vector2(1.0, 0.8)])
		draw_polyline(bent, Color(0.1, 0.06, 0.08, 0.7), 5.0)
		draw_polyline(bent, PALE.lerp(GLOW, 0.4 + 0.4 * pulse), 2.0)
	draw_circle(Vector2.ZERO, 5.0, PALE)
