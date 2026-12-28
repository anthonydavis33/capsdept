extends "res://scripts/game/enemy.gd"
## Keeps away from you and lets out peas every few seconds, up to a limit. They die with it,
## so push through them to the pod.

const PUSHED := 0.6  # of its animation is over when the peas come out
const SAG_SECONDS := 0.35  # for the rest
const FLING := 120.0  # pixels per second, so they spread out

var _out := 0  # peas alive
var _sag_left := 0.0


func _act(to_target: Vector2, delta: float) -> void:
	_turn_towards(to_target, _stats.turn_speed, delta)
	if state == State.CHASE:
		if to_target.length() < Data.pixels(_stats.keep_away):
			velocity = _way_from(target.global_position) * _speed()
		if _cooldown <= 0.0 and _out + _stats.peas <= _stats.most_peas:
			state = State.WINDUP
			_state_left = _stats.windup
	elif state == State.WINDUP:
		if _state_left <= 0.0:
			_sag_left = SAG_SECONDS
			state = State.CHASE
			_cooldown = _stats.attack_interval
			_let_out(to_target)


func _let_out(to_target: Vector2) -> void:
	Feel.sound("throw", 1.3)
	for i in int(_stats.peas):
		var direction := to_target.normalized().rotated(lerpf(-1.0, 1.0, i / (_stats.peas - 1.0)))
		var pea: Node2D = spawn.call("pea", global_position + direction * 4.0)
		pea._push_velocity = direction * FLING
		pea._push_left = PUSH_SECONDS
		_out += 1
		pea.died.connect(_on_pea_died)
		died.connect(pea.wither)


func _on_pea_died() -> void:
	_out -= 1


func _update_vitals(delta: float) -> void:
	_sag_left = maxf(_sag_left - delta, 0.0)
	super(delta)


func _move() -> String:
	return "birth" if state == State.WINDUP or _sag_left > 0.0 else super()


func _move_share(move: String) -> float:
	if move != "birth":
		return super(move)
	return _windup_share() * PUSHED if state == State.WINDUP else lerpf(1.0, PUSHED, _sag_left / SAG_SECONDS)


func debug_text() -> String:
	return super() + "\nPeas %d" % _out
