extends "res://scripts/game/enemy.gd"
## Plants itself, whistles, then blows a long jet of steam that slowly turns after you. Walk round
## with it, dash through, or put a crate in between. Then it has to cool down.

const Steam := preload("res://scripts/game/steam.gd")
const BODY := 6.0  # how much of the player counts
const HOT := Color(1.6, 0.8, 0.6)

var _steam: Steam


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				Feel.sound("dash", 1.8)
				state = State.WINDUP
				_state_left = _stats.windup
				facing = to_target.normalized()
				marker.radius = Data.pixels(_stats.jet_radius)
				marker.lane = Data.pixels(_stats.shown_length)
				marker.rotation = facing.angle()
				marker.color = WARN_COLOR
		State.WINDUP:
			if _state_left <= 0.0:
				state = State.OPEN
				_state_left = _stats.blow_seconds
				_steam = Steam.new()
				_steam.thickness = Data.pixels(_stats.jet_radius)
				add_child(_steam)
				_blow()
		State.OPEN:
			facing = Vector2.from_angle(rotate_toward(facing.angle(), to_target.angle(), _stats.jet_turn * delta))
			_blow()
			if _state_left <= 0.0:
				_steam.queue_free()
				_steam = null
				state = State.DIZZY
				_state_left = _stats.cool_seconds
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _blow() -> void:
	_steam.point(facing, Data.pixels(_stats.jet_length))
	if _steam.touches(target.global_position, BODY):
		target.take_hit(Hit.new(_damage).of("fire"))


func _update_vitals(delta: float) -> void:
	super(delta)
	if state == State.WINDUP:
		sprite.position.x = 1.5 * sin(_state_left * 70.0)
		if _flash <= 0.0:
			sprite.modulate *= Color.WHITE.lerp(HOT, 1.0 - _state_left / _stats.windup)
	else:
		sprite.position.x = 0.0


func _move() -> String:
	return "blow" if state == State.WINDUP or state == State.OPEN else super()


func debug_text() -> String:
	return super() + ("\nCooling down" if state == State.DIZZY else "")
