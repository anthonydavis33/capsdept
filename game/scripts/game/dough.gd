extends "res://scripts/game/lunger.gd"
## Splits in two when it dies, and those split again. Pieces of the same size that stay together
## join up again. So keep them apart, and finish the small ones.

const FLING := 170.0  # pixels per second
const TOUCHING := 42.0  # pixels
const SWELL := 0.25

var _joined := false
var _alone_for := 0.0  # seconds since it split off
var _joining := 0.0


func setup(kind: String, health_factor: float, elite: bool = false) -> void:
	super(kind, health_factor, elite)
	_size *= _stats.size


## Only the first one, or joining and splitting would pay forever.
func ingredient() -> String:
	return "" if _joined else super()


## The pieces come first, so the room never counts as cleared in between.
func _on_vitals_died() -> void:
	if _stats.has("splits_into"):
		var way := facing.orthogonal() if _last_hit == null or _last_hit.push == Vector2.ZERO else _last_hit.push.normalized().orthogonal()
		for side: float in [-1.0, 1.0]:
			var piece: Node2D = spawn.call(_stats.splits_into, global_position + way * side * 5.0)
			piece.facing = way * side
			piece._push_velocity = way * side * FLING
			piece._push_left = PUSH_SECONDS
	super()


func _act(to_target: Vector2, delta: float) -> void:
	super(to_target, delta)
	_alone_for += delta
	var other := _partner()
	_joining = _joining + delta if other != null else 0.0
	if other != null and _joining >= _stats.join_seconds and get_instance_id() < other.get_instance_id():
		_join(other)


func _can_join() -> bool:
	return _stats.has("joins_into") and state == State.CHASE and _alone_for >= _stats.apart_seconds and not vitals.is_dead() and not is_queued_for_deletion()


func _partner() -> Node2D:
	if not _can_join():
		return null
	for other: Node2D in get_tree().get_nodes_in_group(ENEMIES):
		if other != self and other.get_script() == get_script() and other._stats == _stats and other._can_join() and global_position.distance_to(other.global_position) <= TOUCHING:
			return other
	return null


func _join(other: Node2D) -> void:
	Feel.sound("block", 0.6)
	var whole: Node2D = spawn.call(_stats.joins_into, (global_position + other.global_position) / 2.0)
	whole._joined = true
	whole.vitals.health = minf(vitals.health + other.vitals.health, whole.vitals.max_health)
	left.emit()
	other.left.emit()


func _update_vitals(delta: float) -> void:
	super(delta)
	if _stats.has("joins_into"):
		sprite.scale = Vector2.ONE * _size * (1.0 + SWELL * _joining / _stats.join_seconds)
