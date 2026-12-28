extends "res://scripts/game/enemy.gd"
## Mirrors your steps: walk at it and it walks at you, step aside and so does it. Then it leaps at
## the spot halfway between you, where you'd meet, and is stuck there for a moment. So you decide
## where it goes.

const LEAP_HEIGHT := 16.0
const CROUCHED := 0.375  # of its leap, when it takes off
const LANDED := 0.75
const SPLAT_SECONDS := 0.2

var _spot := Vector2.ZERO


func meeting_point() -> Vector2:
	return (global_position + target.global_position) / 2.0


func _act(to_target: Vector2, _delta: float) -> void:
	match state:
		State.CHASE:
			facing = to_target.normalized()
			velocity = _mirrored(facing) + _drift(to_target)
			if _cooldown <= 0.0 and to_target.length() <= Data.pixels(_stats.attack_range) and _is_way_clear():
				state = State.WINDUP
				_state_left = _stats.windup
				marker.radius = Data.pixels(_stats.leap_radius)
				marker.color = WARN_COLOR
				_spot = meeting_point()
		State.WINDUP:
			facing = to_target.normalized()
			if _state_left > _stats.locked_seconds:
				velocity = _mirrored(facing)
				_spot = meeting_point()
			marker.global_position = _spot
			if _state_left <= 0.0:
				state = State.ROLL
				_state_left = _stats.leap_seconds
		State.ROLL:
			velocity = (_spot - global_position) / maxf(_state_left, 1.0 / 60.0)
			if _state_left <= 0.0:
				_land()
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


## Like in a mirror that stands between you.
func _mirrored(way: Vector2) -> Vector2:
	var step: Vector2 = target.velocity
	return (step - 2.0 * step.dot(way) * way) * _quick


## Slowly comes closer by itself, so standing still doesn't last.
func _drift(to_target: Vector2) -> Vector2:
	var next: Vector2 = target.global_position if _is_way_clear() else find_way.call(global_position, target.global_position)
	return global_position.direction_to(next) * _speed() if to_target.length() > BODY_RADIUS * 3.0 else Vector2.ZERO


func _land() -> void:
	velocity = Vector2.ZERO
	Feel.sound("explode", 1.3)
	for victim in _fighters_seen_from(global_position, _spot, Data.pixels(_stats.leap_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))
	state = State.OPEN
	_state_left = _stats.stuck_seconds


func is_weak() -> bool:
	return state == State.OPEN


func _update_vitals(delta: float) -> void:
	super(delta)
	if state == State.ROLL:
		sprite.position.y = -LEAP_HEIGHT * sin(PI * clampf(_state_left / _stats.leap_seconds, 0.0, 1.0))


## It stays down where it landed until it can walk again.
func _move() -> String:
	return "leap" if state in [State.WINDUP, State.ROLL, State.OPEN] else super()


func _move_share(move: String) -> float:
	if move != "leap":
		return super(move)
	match state:
		State.WINDUP:
			return _windup_share() * CROUCHED * 0.99
		State.ROLL:
			return lerpf(LANDED, CROUCHED, _state_left / _stats.leap_seconds) * 0.99
	return lerpf(LANDED, 1.0, (_stats.stuck_seconds - _state_left) / SPLAT_SECONDS)
