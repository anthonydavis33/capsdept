extends Node2D
## Hot glaze on the floor, from the guardian of the Roast Carrots. You slide on it.

const Fighter := preload("res://scripts/game/fighter.gd")
const Effect := preload("res://scripts/game/effect.gd")
const PUDDLE := preload("res://art/effects/puddle.png")
const WIDTH := 58.0
const GLAZE := Color(1.0, 0.66, 0.25)
const FADE_SECONDS := 0.4
const GROW_SECONDS := 0.2

var prey: Fighter
var _radius: float
var _left: float
var _time := 0.0


func setup(spot: Vector2, who: Fighter, radius: float, seconds: float) -> void:
	position = spot
	prey = who
	_radius = radius
	_left = seconds
	z_index = -1


func _ready() -> void:
	add_to_group("shots")


func holds(spot: Vector2) -> bool:
	return global_position.distance_to(spot) <= _radius


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	queue_redraw()
	if _left <= 0.0:
		queue_free()
	elif _time >= GROW_SECONDS and holds(prey.global_position):
		prey.slip()


func _draw() -> void:
	var part := Effect.loop_frame("puddle", PUDDLE, _time * 0.6)
	var size := part.size * _radius * 2.0 / WIDTH * minf(_time / GROW_SECONDS, 1.0)
	draw_texture_rect_region(PUDDLE, Rect2(-size * 0.5, size), part, Color(GLAZE, 0.85 * clampf(_left / FADE_SECONDS, 0.0, 1.0)))
