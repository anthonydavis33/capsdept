extends "res://scripts/game/enemy.gd"
## For enemies with a short jump as their attack: shows a lane, then jumps along it.
## What makes each of them special is in their own script.

const HOP_HEIGHT := 14.0

var _has_hit := false  # one try per jump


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


func _update_vitals(delta: float) -> void:
	super(delta)
	if state == State.ROLL:
		sprite.position.y = -HOP_HEIGHT * sin(PI * _state_left / _stats.hop_seconds)
