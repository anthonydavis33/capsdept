extends Node2D
## Flies out through enemies, turns round at a wall or at full reach, and comes back to its thrower.
## Hits everyone once each way.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const RADIUS := 12.0
const STEP := 6.0  # pixels between checks, so it can't skip past anything
const CATCH_DISTANCE := 16.0
const SPIN := 18.0

var _thrower: Fighter
var _make_hit: Callable  # (victim) -> Hit
var _direction: Vector2
var _speed: float
var _distance_left: float
var _coming_back := false
var _touched: Array[Node2D] = []
var _query := PhysicsShapeQueryParameters2D.new()


## Call before adding the lid to the tree.
func setup(thrower: Fighter, direction: Vector2, make_hit: Callable, speed: float, reach: float) -> void:
	_thrower = thrower
	_direction = direction
	_make_hit = make_hit
	_speed = Data.pixels(speed)
	_distance_left = Data.pixels(reach)


func _ready() -> void:
	add_to_group("shots")
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	_query.shape = shape


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_thrower) or _thrower.vitals.is_dead():
		queue_free()
		return
	$Sprite.rotation += SPIN * delta
	var travel := _speed * delta
	while travel > 0.0:
		var step := minf(travel, STEP)
		travel -= step
		if _coming_back:
			# Straight over crates, so it always gets home.
			position = position.move_toward(_thrower.position, step)
			if position.distance_to(_thrower.position) <= CATCH_DISTANCE:
				queue_free()
				return
		else:
			position += _direction * step
			_distance_left -= step
			if _distance_left <= 0.0 or not _touching(Fighter.WORLD_LAYER).is_empty():
				_coming_back = true
				_touched.clear()
		for victim in _touching(Fighter.ENEMY_LAYER):
			if victim not in _touched:
				_touched.append(victim)
				var hit: Fighter.Hit = _make_hit.call(victim)
				hit.from = global_position
				_thrower.deal(hit, victim)


func _touching(layer: int) -> Array[Node2D]:
	_query.transform.origin = global_position
	_query.collision_mask = layer
	var found: Array[Node2D] = []
	for result in get_world_2d().direct_space_state.intersect_shape(_query):
		found.append(result.collider)
	return found
