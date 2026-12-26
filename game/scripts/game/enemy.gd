extends "res://scripts/game/fighter.gd"
## Notices the player, chases, then winds up and swings at the spot in front of it.
## The swing is locked in when the wind-up starts and only hurts what is inside it when it lands.

enum State { IDLE, CHASE, WINDUP }

const SWING_SHOWN := 0.15
const WARN_COLOR := Color(1.0, 0.6, 0.1, 0.35)
const SWING_COLOR := Color(1.0, 0.1, 0.1, 0.8)

var state := State.IDLE
var target: Node3D
var _windup := 0.0
var _cooldown := 0.0
var _swing_shown := 0.0
var _stats: Dictionary = Data.balance.enemy


func _ready() -> void:
	_start(_stats.stats.max_health)
	_setup_marker(Data.metres(_stats.swing_radius))
	marker.position.z = -Data.metres(_stats.swing_forward)


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_swing_shown = maxf(_swing_shown - delta, 0.0)
	velocity = Vector3.ZERO
	var to_target := target.global_position - global_position if is_instance_valid(target) else Vector3.INF
	to_target.y = 0.0
	match state:
		State.IDLE:
			if to_target.length() <= Data.metres(_stats.notice_range) or vitals.health < vitals.max_health:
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
	_marker_material.albedo_color = WARN_COLOR if state == State.WINDUP else SWING_COLOR


func _chase(to_target: Vector3, delta: float) -> void:
	if not to_target.is_finite():
		return
	_turn_towards(to_target, _stats.turn_speed, delta)
	var facing := -global_basis.z
	if to_target.length() > Data.metres(_stats.attack_range):
		velocity = to_target.normalized() * Data.metres(_stats.stats.move_speed)
	elif _cooldown <= 0.0 and facing.dot(to_target.normalized()) > 0.9:
		state = State.WINDUP
		_windup = _stats.windup
		_cooldown = _stats.attack_interval


func _swing() -> void:
	state = State.CHASE
	_swing_shown = SWING_SHOWN
	var centre := global_position - global_basis.z * Data.metres(_stats.swing_forward)
	for victim in _fighters_in(centre, Data.metres(_stats.swing_radius), PLAYER_LAYER):
		deal(Hit.new(_stats.stats.attack_damage), victim)


func debug_text() -> String:
	return _debug_lines(_stats.stats.move_speed, str(int(_stats.stats.attack_damage)), [] as Array[String])
