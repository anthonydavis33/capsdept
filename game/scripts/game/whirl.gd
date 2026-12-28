extends Node2D
## The player's twister: wanders along and takes the enemies it touches with it.

const Fighter := preload("res://scripts/game/fighter.gd")
const WHIRLS := "whirls"
const Effect := preload("res://scripts/game/effect.gd")
const ART := preload("res://art/effects/twist.png")  # blue, so it isn't mistaken for a Twister's
const ART_WIDTH := 58.0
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
	var part := Effect.loop_frame("twist", ART, _time)
	var size := part.size * _radius * 2.0 / ART_WIDTH
	draw_texture_rect_region(ART, Rect2(Vector2(2.0 * sin(_time * 12.0), 8.0) - size * Vector2(0.5, 0.92), size), part, Color(1, 1, 1, clampf(_left / FADE_SECONDS, 0.0, 1.0)))
