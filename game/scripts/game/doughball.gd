extends Node2D
## Hops at the nearest enemy and thumps it once. Two that meet on the way join into a bigger one
## that hits as hard as both.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const BALLS := "doughballs"
const COLOR := Color(0.95, 0.82, 0.6)
const LIGHT := Color(1.0, 0.94, 0.8)
const DARK := Color(0.45, 0.28, 0.16)
const TOUCHING := 13.0
const REACH := 20.0
const FADE_SECONDS := 0.3

var size := 1  # how many are in it
var _left: float
var _speed: float
var _start_in := 0.25  # seconds before it goes, so you see them and they can meet
var _slide: Vector2
var _thump: Callable  # (enemy, size, way)
var _time := randf()


func setup(spot: Vector2, way: Vector2, rules: Dictionary, thump: Callable) -> void:
	position = spot
	_slide = way * 90.0
	_left = rules.seconds
	_speed = Data.pixels(rules.speed)
	_thump = thump


func _ready() -> void:
	add_to_group("shots")
	add_to_group(BALLS)


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():  # already part of another one
		return
	_time += delta
	_left -= delta
	_start_in -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if _start_in > 0.0:
		position += _slide * delta
		return
	for other: Node2D in get_tree().get_nodes_in_group(BALLS):
		if other != self and not other.is_queued_for_deletion() and other.position.distance_to(position) <= TOUCHING:
			size += other.size
			other.queue_free()
	var nearest: Node2D = null
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.collision_layer & Fighter.ENEMY_LAYER and not enemy.vitals.is_dead() and not enemy.is_queued_for_deletion():
			if nearest == null or global_position.distance_to(enemy.global_position) < global_position.distance_to(nearest.global_position):
				nearest = enemy
	if nearest == null:
		return
	var way := global_position.direction_to(nearest.global_position)
	global_position = global_position.move_toward(nearest.global_position, _speed * delta)
	if global_position.distance_to(nearest.global_position) <= REACH:
		queue_free()
		_thump.call(nearest, size, way)


func _draw() -> void:
	var radius := 5.0 * sqrt(size) * minf(_left / FADE_SECONDS, 1.0)
	var middle := Vector2(0, -radius - 6.0 * absf(sin(_time * 10.0)))
	draw_circle(middle, radius + 1.5, DARK)
	draw_circle(middle, radius, COLOR)
	draw_circle(middle - Vector2.ONE * radius * 0.3, radius * 0.45, LIGHT)
