extends "res://scripts/game/fighter.gd"
## Notices the player, chases, then winds up and swings at the spot in front of it.
## The swing is locked in when the wind-up starts and only hurts what is inside it when it lands.

enum State { IDLE, CHASE, WINDUP }

const BODY_RADIUS := 6.0
const SWING_SHOWN := 0.15
const WARN_COLOR := Color(1.0, 0.6, 0.1, 0.35)
const SWING_COLOR := Color(1.0, 0.1, 0.1, 0.8)

var state := State.IDLE
var target: Node2D
var find_way: Callable  # (from, to) -> the point to walk to next, from the room
var _windup := 0.0
var _cooldown := 0.0
var _swing_shown := 0.0
var _stats: Dictionary = Data.balance.enemy


func _ready() -> void:
	_start(_stats.stats.max_health)
	marker.radius = Data.pixels(_stats.swing_radius)
	marker.visible = false


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_swing_shown = maxf(_swing_shown - delta, 0.0)
	velocity = Vector2.ZERO
	var to_target := target.global_position - global_position if is_instance_valid(target) else Vector2.INF
	match state:
		State.IDLE:
			if to_target.length() <= Data.pixels(_stats.notice_range) or vitals.health < vitals.max_health:
				state = State.CHASE
		State.CHASE:
			_chase(to_target, delta)
		State.WINDUP:
			_windup -= delta
			if _windup <= 0.0:
				_swing()
	if _push_left > 0.0:
		velocity = _push_velocity
	move_and_slide()
	marker.visible = state == State.WINDUP or _swing_shown > 0.0
	marker.position = facing * Data.pixels(_stats.swing_forward)
	marker.color = WARN_COLOR if state == State.WINDUP else SWING_COLOR


func _chase(to_target: Vector2, delta: float) -> void:
	if not to_target.is_finite():
		return
	_turn_towards(to_target, _stats.turn_speed, delta)
	var clear := _is_way_clear()
	if to_target.length() > Data.pixels(_stats.attack_range) or not clear:
		var next: Vector2 = target.global_position if clear else find_way.call(global_position, target.global_position)
		velocity = global_position.direction_to(next) * Data.pixels(_stats.stats.move_speed)
	elif _cooldown <= 0.0 and facing.dot(to_target.normalized()) > 0.9:
		state = State.WINDUP
		_windup = _stats.windup
		_cooldown = _stats.attack_interval


## Whether the whole body could walk straight at the target.
func _is_way_clear() -> bool:
	var side := global_position.direction_to(target.global_position).orthogonal() * BODY_RADIUS
	for offset: Vector2 in [side, -side]:
		var sight := PhysicsRayQueryParameters2D.create(global_position + offset, target.global_position + offset, WORLD_LAYER)
		if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty():
			return false
	return true


func _swing() -> void:
	state = State.CHASE
	_swing_shown = SWING_SHOWN
	var centre := global_position + facing * Data.pixels(_stats.swing_forward)
	for victim in _fighters_in(centre, Data.pixels(_stats.swing_radius), PLAYER_LAYER):
		deal(Hit.new(_stats.stats.attack_damage), victim)


func debug_text() -> String:
	return _debug_lines(_stats.stats.move_speed, str(int(_stats.stats.attack_damage)), [] as Array[String])
