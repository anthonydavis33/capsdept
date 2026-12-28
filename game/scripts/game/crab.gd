extends "res://scripts/game/enemy.gd"
## Walks at you behind a big claw that stops every hit from the front. It turns slowly, so get
## behind it, or dodge its snap: the claw stays open for a moment afterwards.

const GUARD_COLOR := Color(1.0, 0.85, 0.6, 0.9)
const GUARD_DISTANCE := 27.0
const OPEN_COLOR := Color(1.25, 1.1, 0.9)
const RAISED := 3.0 / 8.0  # of its snap, when the claw is up
const SNAP_SECONDS := 0.4


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			var aimed := absf(facing.angle_to(to_target)) <= deg_to_rad(_stats.snap_within)
			if _approach(to_target, delta) and aimed:
				_ready_snap()
		State.WINDUP:
			if _state_left <= 0.0:
				_snap()
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


## At a steady speed, unlike the others, so you can count on getting round it.
func _turn_towards(direction: Vector2, speed: float, delta: float) -> void:
	facing = Vector2.from_angle(rotate_toward(facing.angle(), direction.angle(), speed * delta))


func _ready_snap() -> void:
	state = State.WINDUP
	_state_left = _stats.windup
	marker.position = facing * Data.pixels(_stats.snap_forward)
	marker.radius = Data.pixels(_stats.snap_radius)
	marker.color = WARN_COLOR


func _snap() -> void:
	Feel.sound("swing", 0.8)
	for victim in _fighters_in(marker.global_position, marker.radius, PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))
	state = State.OPEN
	_state_left = _stats.open_seconds


func _blocks(hit: Hit) -> bool:
	if state == State.OPEN or not hit.from.is_finite():
		return false
	return absf(facing.angle_to(hit.from - global_position)) <= deg_to_rad(_stats.guard_degrees / 2.0)


func _update_vitals(delta: float) -> void:
	super(delta)
	if state == State.OPEN and _flash <= 0.0:
		sprite.modulate *= OPEN_COLOR
	queue_redraw()


## The side that is guarded.
func _draw() -> void:
	if state != State.OPEN:
		var half := deg_to_rad(_stats.guard_degrees / 2.0)
		draw_arc(Vector2.ZERO, GUARD_DISTANCE * _size, facing.angle() - half, facing.angle() + half, 16, GUARD_COLOR, 3.0)


func _move() -> String:
	return "snap" if state == State.WINDUP or state == State.OPEN else super()


func _move_share(move: String) -> float:
	if move != "snap":
		return super(move)
	if state == State.WINDUP:
		return _windup_share() * RAISED * 0.99
	return lerpf(RAISED, 1.0, minf((_stats.open_seconds - _state_left) / SNAP_SECONDS, 1.0))


func is_weak() -> bool:
	return state == State.OPEN


func debug_text() -> String:
	return super() + ("\nOpen" if state == State.OPEN else "")
