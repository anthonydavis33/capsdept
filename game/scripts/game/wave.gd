extends Node2D
## A wave of soup from Bouillabaisse: rolls on until a wall stops it, and takes the enemies in front
## of it along.

const Fighter := preload("res://scripts/game/fighter.gd")
const WAVES := "waves"
const WATER := Color(0.2, 0.55, 0.85, 0.5)
const LIGHTER := Color(0.45, 0.8, 0.95, 0.6)
const FOAM := Color(0.95, 1.0, 1.0, 0.95)
const FADE_SECONDS := 0.25
const CATCH := 0.12  # seconds of sliding at a time
const AHEAD := 18.0  # how far in front of it and behind it someone is caught
const BEHIND := 26.0
const BOW := 20.0  # the ends hang back
const POINTS := 14

var prey: Node2D  # takes only the player along, if a guardian sent it
var _way: Vector2
var _speed: float
var _left: float
var _half: float
var _touch: Callable  # (enemy), once each
var _time := 0.0
var _touched: Array[int] = []


func setup(spot: Vector2, way: Vector2, speed: float, seconds: float, half_width: float, touch: Callable) -> void:
	position = spot
	rotation = way.angle()
	_way = way
	_speed = speed
	_left = seconds + FADE_SECONDS
	_half = half_width
	_touch = touch


func _ready() -> void:
	add_to_group("shots")
	add_to_group(WAVES)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if _left <= FADE_SECONDS:
		return
	var ahead := PhysicsRayQueryParameters2D.create(global_position, global_position + _way * (_speed * delta + 10.0), Fighter.WORLD_LAYER)
	if not get_world_2d().direct_space_state.intersect_ray(ahead).is_empty():
		_left = FADE_SECONDS
		return
	position += _way * _speed * delta
	for enemy: Node2D in (get_tree().get_nodes_in_group("enemies") if prey == null else [prey]):
		if (enemy != prey and not enemy.collision_layer & Fighter.ENEMY_LAYER) or enemy.vitals.is_dead():
			continue
		var there := to_local(enemy.global_position)
		if absf(there.y) > _half or there.x > AHEAD or there.x < -BEHIND:
			continue
		if enemy == prey:
			enemy.pull(_way * _speed * 0.8)
		elif enemy.has_method("slide"):
			enemy.slide(_way * _speed, CATCH, func(_enemy: Node2D) -> void: pass)
		if enemy.get_instance_id() not in _touched:
			_touched.append(enemy.get_instance_id())
			_touch.call(enemy)


func _draw() -> void:
	var seen := clampf(_left / FADE_SECONDS, 0.0, 1.0)
	var size := _half * minf(0.5 + _time / 0.15, 1.0)
	var front := PackedVector2Array()
	var middle := PackedVector2Array()
	var back := PackedVector2Array()
	for i in POINTS:
		var share := 2.0 * i / (POINTS - 1.0) - 1.0
		var hang := -BOW * share * share
		var ripple := 2.5 * sin(_time * 18.0 + i * 1.7)
		var thick := 1.0 - share * share * 0.85
		front.append(Vector2(8.0 + hang + ripple, share * size))
		middle.append(Vector2(8.0 + hang + ripple - 11.0 * thick, share * size))
		back.append(Vector2(8.0 + hang - 30.0 * thick - ripple, share * size * 0.92))
	for part: Array in [[back, WATER], [middle, LIGHTER]]:
		var shape: PackedVector2Array = part[0].duplicate()
		shape.reverse()
		draw_colored_polygon(front + shape, Color(part[1], part[1].a * seen))
	draw_polyline(front, Color(FOAM, FOAM.a * seen), 3.0)
	for i in range(1, POINTS - 1, 2):
		draw_rect(Rect2(back[i] + Vector2(-3.0 + 4.0 * sin(_time * 11.0 + i), -1.5), Vector2(3, 3)), Color(FOAM, 0.7 * seen))
