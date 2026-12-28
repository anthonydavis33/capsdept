extends "res://scripts/game/lunger.gd"
## Headbutts you. Breaking its shell isn't enough: a yolk crawls out, and grows a new shell unless
## you finish it in time. Nothing carries over from one hit, so even a huge one only breaks the shell.

var is_yolk := false


func _on_vitals_died() -> void:
	if is_yolk:
		super()
		return
	Feel.peeled(sprite, Color(str(_stats.color)))
	_become(true, _stats.yolk_health * _health_factor)
	state = State.OPEN
	_state_left = _stats.yolk_seconds
	asleep = 0.0


func _act(to_target: Vector2, delta: float) -> void:
	if not is_yolk:
		super(to_target, delta)
		return
	velocity = _way_from(target.global_position) * Data.pixels(_stats.yolk_speed)
	_turn_towards(to_target, _stats.turn_speed, delta)
	if _state_left <= 0.0:
		_become(false, _max_health * _stats.new_shell_health)
		state = State.CHASE
		_cooldown = _stats.attack_interval


func _become(yolk: bool, health: float) -> void:
	is_yolk = yolk
	vitals.max_health = roundf(health)
	vitals.health = vitals.max_health


func head_row() -> int:
	return int(_moves.yolk.row) if is_yolk else 0


func _move() -> String:
	return "yolk" if is_yolk else super()


## It always wobbles, also when it's cornered.
func _move_share(move: String) -> float:
	return fmod(_move_time / _moves[move].seconds, 1.0) if move == "yolk" else super(move)


## Its new shell.
func progress() -> float:
	return 1.0 - _state_left / _stats.yolk_seconds if is_yolk else -1.0


func debug_text() -> String:
	return super() + ("\nNew shell in %.1f" % _state_left if is_yolk else "")
