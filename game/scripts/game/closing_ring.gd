extends Node2D
## The player's coil: a burning ring that closes in on its middle, then does something there.

const Effect := preload("res://scripts/game/effect.gd")
const FIRE := preload("res://art/effects/fire_blue.png")
const LIGHT := preload("res://art/effects/light.png")
const GLOW := Color(0.25, 0.6, 1.0, 0.55)
const APART := 17.0  # pixels between flames

var _radius: float
var _seconds: float
var _then: Callable
var _time := 0.0


func setup(spot: Vector2, radius: float, seconds: float, then: Callable) -> void:
	position = spot
	_radius = radius
	_seconds = seconds
	_then = then


func _ready() -> void:
	add_to_group("shots")
	z_index = -1


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= _seconds:
		queue_free()
		_then.call()


func _draw() -> void:
	var share := minf(_time / _seconds, 1.0)
	var radius := _radius * lerpf(1.0, 0.25, share)
	draw_texture_rect(LIGHT, Rect2(-Vector2.ONE * radius * 1.4, Vector2.ONE * radius * 2.8), false, GLOW)
	var flames := maxi(int(TAU * _radius / APART), 6)
	var spots: Array[Vector2] = []
	for i in flames:
		spots.append(Vector2.from_angle(TAU * i / flames + share * 2.5) * radius)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for i in flames:
		var part := Effect.loop_frame("fire_blue", FIRE, _time + i * 0.13)
		draw_texture_rect_region(FIRE, Rect2(spots[i] - part.size * Vector2(0.5, 0.72) * 0.75, part.size * 0.75), part)
