extends Node2D
## A player shot. Hits the first enemy or wall it touches.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const RADIUS := 3.0
const STEP := 3.0  # pixels between checks, so fast shots can't skip into or past anything

var _shooter: Fighter
var _hit: Hit
var _direction: Vector2
var _distance_left: float
var _query := PhysicsShapeQueryParameters2D.new()


## Call before adding the shot to the tree.
func setup(shooter: Fighter, direction: Vector2, hit: Hit) -> void:
	_shooter = shooter
	_hit = hit
	_direction = direction
	_distance_left = Data.pixels(Data.balance.player.shot_range)


func _ready() -> void:
	$Sprite.modulate = Fighter.effect_color(_hit.effects, Color.WHITE)
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	_query.shape = shape
	_query.collision_mask = Fighter.WORLD_LAYER | Fighter.ENEMY_LAYER


func _physics_process(delta: float) -> void:
	var travel := minf(Data.pixels(Data.balance.player.shot_speed) * delta, _distance_left)
	_distance_left -= travel
	while travel > 0.0:
		var step := minf(travel, STEP)
		travel -= step
		position += _direction * step
		_query.transform.origin = global_position
		var touched := get_world_2d().direct_space_state.intersect_shape(_query, 1)
		if not touched.is_empty():
			if touched[0].collider is Fighter and is_instance_valid(_shooter):
				_shooter.deal(_hit, touched[0].collider)
			queue_free()
			return
	if _distance_left <= 0.0:
		queue_free()
