extends "res://scripts/game/enemy.gd"
## For enemies with a short jump as their attack: shows a lane, then jumps along it.
## What makes each of them special is in their own script.

const HOP_HEIGHT := 14.0
const READY := 0.5  # of the picture of its jump, when it takes off
const DOWN_SECONDS := 0.2  # after landing

var _has_hit := false  # one try per jump
var _since_jump := DOWN_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				state = State.WINDUP
				_state_left = _stats.windup
				facing = to_target.normalized()
				marker.radius = Data.pixels(_stats.hop_radius)
				marker.lane = Data.pixels(_stats.hop_speed) * _stats.hop_seconds
				marker.rotation = facing.angle()
				marker.color = WARN_COLOR
		State.WINDUP:
			if _state_left <= 0.0:
				state = State.ROLL
				_state_left = _stats.hop_seconds
				_has_hit = false
		State.ROLL:
			velocity = facing * Data.pixels(_stats.hop_speed)
			if not _has_hit:
				for victim in _fighters_in(global_position, Data.pixels(_stats.hop_radius), PLAYER_LAYER):
					_has_hit = true
					_landed_on(victim)
			if _state_left <= 0.0:
				state = State.CHASE
				velocity = Vector2.ZERO
				_cooldown = _stats.attack_interval


func _landed_on(victim: Node2D) -> void:
	victim.take_hit(Hit.new(_damage))


## Those that have a picture of their jump call it `lunge` in moves.json.
func _move() -> String:
	if not _moves.has("lunge"):
		return super()
	if state == State.WINDUP or state == State.ROLL or (_since_jump < DOWN_SECONDS and velocity == Vector2.ZERO):
		return "lunge"
	return super()


func _move_share(move: String) -> float:
	if move != "lunge":
		return super(move)
	if state == State.WINDUP:
		return _windup_share() * READY * 0.99
	return lerpf(READY, 1.0, 1.0 - _state_left / _stats.hop_seconds) if state == State.ROLL else 1.0


func _update_vitals(delta: float) -> void:
	_since_jump = 0.0 if state == State.ROLL else _since_jump + delta
	super(delta)
	if state == State.ROLL:
		sprite.position.y = -HOP_HEIGHT * sin(PI * _state_left / _stats.hop_seconds)
