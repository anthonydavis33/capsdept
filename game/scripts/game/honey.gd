extends "res://scripts/game/lunger.gd"
## Jumps at you and holds on. That doesn't hurt, but the others get you while you can't walk.
## Dash to get free, or kill it first.

const LEANED := 0.6  # of its animation is over when it jumps

var _holding := false


func _ready() -> void:
	super()
	died.connect(_let_go)


func _act(to_target: Vector2, delta: float) -> void:
	if not _holding:
		super(to_target, delta)
		return
	if target.is_held() and _state_left > 0.0:
		global_position = target.global_position + Vector2(0, 1)  # in front
	else:
		_let_go()
		state = State.CHASE
		_cooldown = _stats.rest_after_hold


func _landed_on(victim: Node2D) -> void:
	if victim.hold(_stats.hold_seconds):
		Feel.sound("block", 0.5)
		_holding = true
		state = State.OPEN
		_state_left = _stats.hold_seconds


func _let_go() -> void:
	if _holding and is_instance_valid(target):
		target.let_go()
	_holding = false


## Pushes don't tear it off, only dashing or killing it does.
func _make_room() -> void:
	if _holding:
		velocity = Vector2.ZERO
	else:
		super()


func _update_vitals(delta: float) -> void:
	super(delta)
	if _holding:
		sprite.modulate.a = 0.6  # so you can still see yourself


## Leans back first, then reaches out in the jump, and holds on like that.
func _move() -> String:
	return "lunge" if state in [State.WINDUP, State.ROLL] or _holding else super()


func _move_share(move: String) -> float:
	if move != "lunge":
		return super(move)
	match state:
		State.WINDUP:
			return _windup_share() * LEANED
		State.ROLL:
			return lerpf(1.0, LEANED, _state_left / _stats.hop_seconds)
	return 1.0


func debug_text() -> String:
	return super() + ("\nHolding you" if _holding else "")
