extends "res://scripts/game/miniboss.gd"
## Rooted in one spot. Her roots burst out of every other row or column of the floor, so you stand
## in between. She also plants sprouts that heal her until you cut them down. Cutting down all of
## them gives you a while before she can plant again. Once she's furious,
## the rows in between follow right after.

const Roots := preload("res://scripts/game/roots.gd")
const SLAMMED := 0.625  # of her animation is over when her hands are down
const RISE_SECONDS := 0.4  # for the rest
const SPROUT_TILES: Array[Vector2] = [Vector2(-13, -6), Vector2(0, -7), Vector2(13, -6), Vector2(-13, 6), Vector2(0, 7), Vector2(13, 6)]

var sprouts: Array = []
var _alone := INF  # seconds without any sprouts
var _cast_time := INF  # since she began to raise her arms
var _slam_after := 0.0


func _act(to_target: Vector2, _delta: float) -> void:
	facing = to_target.normalized()
	if state != State.CHASE or _cooldown > 0.0:
		return
	_cooldown = _stats.attack_interval + _stats.windup
	if _alone >= _stats.replant_seconds:
		_plant()
	else:
		_send_roots(randi() % 2 == 0)


func _cast(seconds: float) -> void:
	_cast_time = 0.0
	_slam_after = seconds


func _update_vitals(delta: float) -> void:
	_cast_time += delta
	sprouts = sprouts.filter(func(sprout: Variant) -> bool: return is_instance_valid(sprout) and not sprout.is_queued_for_deletion())
	_alone = _alone + delta if sprouts.is_empty() else 0.0
	super(delta)


func _move() -> String:
	return "cast" if _cast_time < _slam_after + RISE_SECONDS else super()


func _move_share(move: String) -> float:
	if move != "cast":
		return super(move)
	if _cast_time < _slam_after:
		return SLAMMED * _cast_time / _slam_after
	return lerpf(SLAMMED, 1.0, (_cast_time - _slam_after) / RISE_SECONDS)


func _send_roots(upright: bool) -> void:
	_cast(_stats.windup)
	var first := randi() % 2
	_add_roots(upright, first, _stats.windup)
	if angry:
		_add_roots(upright, 1 - first, _stats.windup + _stats.again_after)
		_cooldown += _stats.again_after


func _add_roots(upright: bool, offset: int, seconds: float) -> void:
	var roots := Roots.new()
	roots.setup(target, _damage, upright, offset, Data.pixels(_stats.row_width), seconds, _stats.windup)
	roots.position = target.room_centre
	died.connect(roots.queue_free)
	target.get_parent().add_child(roots)


func _plant() -> void:
	Feel.sound("throw", 0.6)
	_cast(0.3)
	var spots := SPROUT_TILES.duplicate()
	spots.shuffle()
	for spot: Vector2 in spots:
		var where: Vector2 = target.room_centre + spot * Data.TILE_PIXELS
		if sprouts.size() >= int(_stats.sprouts) or _is_taken(where):
			continue
		var sprout: Node2D = spawn.call("sprout", where)
		sprout.mother = self
		died.connect(sprout.wither)
		sprouts.append(sprout)
	if _alone == INF:
		announced.emit("Her sprouts heal her. Cut them down!")


func _is_taken(where: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = where
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


## Roots hold her in place.
func _make_room() -> void:
	velocity = Vector2.ZERO
