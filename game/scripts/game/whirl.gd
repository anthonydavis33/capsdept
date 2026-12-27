extends Node2D
## The player's twister: wanders along and takes the enemies it touches with it.

const Fighter := preload("res://scripts/game/fighter.gd")
const WHIRLS := "whirls"
const WIND := Color(0.6, 0.85, 1.0, 0.75)  # blue, so it isn't mistaken for a Twister's
const RINGS := 5
const FADE_SECONDS := 0.25
const CATCH := 0.12  # seconds of sliding at a time

var _way: Vector2
var _speed: float
var _left: float
var _radius: float
var _again: float
var _touch: Callable  # (enemy)
var _time := 0.0
var _touched: Dictionary[int, float] = {}  # enemy's instance id -> when


func setup(spot: Vector2, way: Vector2, speed: float, seconds: float, radius: float, again: float, touch: Callable) -> void:
	position = spot
	_way = way
	_speed = speed
	_left = seconds + FADE_SECONDS
	_radius = radius
	_again = again
	_touch = touch


func _ready() -> void:
	add_to_group("shots")
	add_to_group(WHIRLS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if _left <= FADE_SECONDS:
		return
	var ahead := PhysicsRayQueryParameters2D.create(global_position, global_position + _way * (_speed * delta + 14.0), Fighter.WORLD_LAYER)
	if get_world_2d().direct_space_state.intersect_ray(ahead).is_empty():
		position += _way * _speed * delta
	else:
		_way = -_way.rotated(0.6)
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.collision_layer & Fighter.ENEMY_LAYER or enemy.vitals.is_dead() or global_position.distance_to(enemy.global_position) > _radius:
			continue
		if enemy.has_method("slide"):
			var inside := global_position + Vector2.from_angle(_time * 14.0) * _radius * 0.3
			enemy.slide(((inside - enemy.global_position) / CATCH).limit_length(_speed * 2.0), CATCH, func(_enemy: Node2D) -> void: pass)
		if _time - _touched.get(enemy.get_instance_id(), -INF) >= _again:
			_touched[enemy.get_instance_id()] = _time
			_touch.call(enemy)


func _draw() -> void:
	var color := WIND
	color.a *= clampf(_left / FADE_SECONDS, 0.0, 1.0)
	for i in RINGS:
		var share := (i + 1.0) / RINGS
		var middle := Vector2(3.0 * sin(_time * 12.0 + i), 8.0 - 36.0 * share)
		draw_set_transform(middle, 0.0, Vector2(1.0, 0.4))
		var start := _time * 16.0 + i
		draw_arc(Vector2.ZERO, _radius * lerpf(0.25, 0.85, share), start, start + TAU * 0.8, 20, color, 4.0)
	draw_set_transform(Vector2.ZERO)
