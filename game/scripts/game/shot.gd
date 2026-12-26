extends Node2D
## Hits the first wall or fighter on the target layer that it touches.
## The sprite is drawn at chest height, above the spot on the floor that counts.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const Feel := preload("res://scripts/game/feel.gd")
const RADIUS := 6.0
const STEP := 6.0  # pixels between checks, so fast shots can't skip into or past anything

var texture: Texture2D  # optional, drawn pointing right
var radius := RADIUS
var bounces := 0  # off walls and crates
var _shooter: Fighter
var _hit: Hit
var _direction: Vector2
var _speed: float
var _targets: int
var _distance_left: float
var _query := PhysicsShapeQueryParameters2D.new()


## Call before adding the shot to the tree.
func setup(shooter: Fighter, direction: Vector2, hit: Hit, speed: float, reach: float, targets: int) -> void:
	_shooter = shooter
	_hit = hit
	_direction = direction
	_speed = Data.pixels(speed)
	_distance_left = Data.pixels(reach)
	_targets = targets


func _ready() -> void:
	add_to_group("shots")
	$Sprite.modulate = Fighter.effect_color(_hit.effects, Color.WHITE)
	if texture != null:
		$Sprite.texture = texture
		$Sprite.rotation = _direction.angle()
	var shape := CircleShape2D.new()
	shape.radius = radius
	$Sprite.scale *= radius / RADIUS
	_query.shape = shape
	_query.collision_mask = Fighter.WORLD_LAYER | _targets


func _physics_process(delta: float) -> void:
	var travel := minf(_speed * delta, _distance_left)
	_distance_left -= travel
	while travel > 0.0:
		var step := minf(travel, STEP)
		travel -= step
		position += _direction * step
		_query.transform.origin = global_position
		var touched := get_world_2d().direct_space_state.intersect_shape(_query, 1)
		if not touched.is_empty():
			var victim: Object = touched[0].collider
			if bounces > 0 and victim is not Fighter:
				_bounce(step)
				continue
			_hit.from = global_position - _direction * RADIUS
			if victim is Fighter:
				# The shooter may be dead by now, but its shot still counts.
				if is_instance_valid(_shooter):
					_shooter.deal(_hit, victim)
				else:
					victim.take_hit(_hit)
			queue_free()
			return
	if _distance_left <= 0.0:
		queue_free()


## Tiles are square, so walls only face four ways.
func _bounce(step: float) -> void:
	bounces -= 1
	Feel.sound("block", 0.8)
	var normal: Vector2 = get_world_2d().direct_space_state.get_rest_info(_query).get("normal", -_direction)
	normal = Vector2(signf(normal.x), 0) if absf(normal.x) > absf(normal.y) else Vector2(0, signf(normal.y))
	position -= _direction * step  # out of the wall again
	_direction = _direction.bounce(normal) if _direction.dot(normal) < 0.0 else -_direction
