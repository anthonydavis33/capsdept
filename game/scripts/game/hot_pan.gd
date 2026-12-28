extends Node2D
## What Shakshuka leaves where an enemy died. Whoever cooked it attacks faster while standing in it.

const Fighter := preload("res://scripts/game/fighter.gd")
const LIGHT := preload("res://art/effects/light.png")
const PANS := "hot_pans"
const SAUCE := Color(0.86, 0.24, 0.1)
const EGG := Color(1.0, 0.97, 0.9)
const YOLK := Color(1.0, 0.75, 0.15)
const IRON := Color(0.17, 0.16, 0.2)
const RIM := Color(0.36, 0.35, 0.42)
const GLOW := Color(1.0, 0.55, 0.15, 0.55)
const FLAT := 0.62  # seen from above at an angle, like everything on the floor
const FADE_SECONDS := 0.5
const LINGER := 0.1  # seconds it still counts after stepping out

var _player: Fighter
var _left: float
var _radius: float
var _speed: float
var _time := 0.0


func setup(spot: Vector2, player: Fighter, seconds: float, radius: float, speed: float) -> void:
	position = spot
	_player = player
	_left = seconds
	_radius = radius
	_speed = speed
	z_index = -1


func _ready() -> void:
	add_to_group("shots")
	add_to_group(PANS)


func holds(spot: Vector2) -> bool:
	return global_position.distance_to(spot) <= _radius


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if holds(_player.global_position):
		_player.hurry(LINGER, _speed)


func _draw() -> void:
	var seen := minf(_left / FADE_SECONDS, 1.0)
	var size := _radius * minf(0.3 + _time / 0.12, 1.0)
	var glow := size * (1.7 + 0.08 * sin(_time * 7.0))
	draw_texture_rect(LIGHT, Rect2(-Vector2(glow, glow * FLAT), Vector2(glow, glow * FLAT) * 2.0), false, Color(GLOW, GLOW.a * seen))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, FLAT))
	draw_line(Vector2(size * 0.8, 0), Vector2(size * 1.75, size * 0.35), Color(IRON, seen), 9.0)
	draw_circle(Vector2(0, 5), size, Color(IRON, seen))
	draw_circle(Vector2.ZERO, size, Color(RIM, seen))
	draw_circle(Vector2.ZERO, size * 0.88, Color(SAUCE, seen))
	for i in 3:
		var spot := Vector2.from_angle(TAU * i / 3.0 + 0.5) * size * 0.45
		draw_circle(spot, size * 0.25, Color(EGG, seen))
		draw_circle(spot + Vector2(1, -1), size * 0.11, Color(YOLK, seen))
	for i in 5:  # it simmers
		var pop := fmod(_time * 1.6 + i * 0.37, 1.0)
		draw_circle(Vector2.from_angle(i * 2.4 + 1.0) * size * 0.68, 3.0 * pop, Color(SAUCE.lightened(0.35), (1.0 - pop) * seen))
	draw_set_transform(Vector2.ZERO)
