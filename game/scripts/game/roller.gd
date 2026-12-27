extends Node2D
## The player's date ball: rolls on through enemies, hits each once and grows on the way. It breaks
## at a wall or at the end.

const Fighter := preload("res://scripts/game/fighter.gd")
const DateBall := preload("res://scripts/game/date_ball.gd")
const EDGE := Color(1.0, 0.85, 0.35)
const LOOKS := 1.0 / 6.0  # of its radius it moves between checks for a wall

var _way: Vector2
var _speed: float
var _seconds: float
var _radius: float
var _grows: float
var _touch: Callable  # (enemy, way, how much it has grown)
var _over: Callable  # (where, touched enemies)
var _time := 0.0
var _rolled := 0.0
var _touched: Array[int] = []


func setup(spot: Vector2, way: Vector2, speed: float, seconds: float, radius: float, grows: float, touch: Callable, over: Callable) -> void:
	position = spot
	_way = way
	_speed = speed
	_seconds = seconds
	_radius = radius
	_grows = grows
	_touch = touch
	_over = over


func _ready() -> void:
	add_to_group("shots")


func _size() -> float:
	return lerpf(1.0, _grows, minf(_time / _seconds, 1.0))


func _physics_process(delta: float) -> void:
	_time += delta
	var step := _way * _speed * delta
	_rolled += step.length() / (_radius * _size())
	queue_redraw()
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, global_position + step + _way * _radius * LOOKS, Fighter.WORLD_LAYER))
	if wall.is_empty():
		position += step
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.get_instance_id() not in _touched and enemy.collision_layer & Fighter.ENEMY_LAYER and not enemy.vitals.is_dead() and global_position.distance_to(enemy.global_position) <= _radius * _size() + 8.0:
			_touched.append(enemy.get_instance_id())
			_touch.call(enemy, _way, _size())
	if wall.is_empty() and _time < _seconds:
		return
	queue_free()
	var found: Array[Node2D] = []
	for id in _touched:
		var enemy := instance_from_id(id)
		if enemy != null and not enemy.is_queued_for_deletion() and global_position.distance_to(enemy.global_position) <= _radius * _size() * 2.0:
			found.append(enemy)
	_over.call(global_position, found)


func _draw() -> void:
	var radius := _radius * _size()
	draw_circle(Vector2(0, 8.0 - radius), radius + 3.0, EDGE)
	DateBall.paint(self, radius, _rolled)
