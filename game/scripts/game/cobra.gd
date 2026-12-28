extends "res://scripts/game/miniboss.gd"
## Strikes three times in a row, each at where you are by then. Then its tail coils around you and
## closes in: leave through the gap or dash through. If it squeezes nothing it's dizzy for a while.
## Once it's furious the gap goes round, and its strikes leave fire.

const Coil := preload("res://scripts/game/coil.gd")
const Flame := preload("res://scripts/game/flame.gd")
const WAYS_OUT := 16
const DRAWN := 0.5  # of its strike, when its head shoots forward
const BACK_SECONDS := 0.2
const PAST := 40.0  # pixels that must be free beyond the ring

var _turn := 0
var _strikes_left := 0
var _has_hit := false
var _winding := 1.0  # how long this wind-up takes
var _since_strike := BACK_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				_turn += 1
				if _turn % 2 == 1:
					_strikes_left = int(_stats.strikes)
					_aim(to_target, _stats.windup)
				else:
					_coil_up()
		State.WINDUP:
			if _state_left <= 0.0:
				Feel.sound("swing", 0.7)
				state = State.ROLL
				_state_left = _stats.strike_seconds
				_has_hit = false
		State.ROLL:
			_strike(to_target)
		State.OPEN:
			facing = to_target.normalized()  # until its tail is done
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _aim(to_target: Vector2, seconds: float) -> void:
	state = State.WINDUP
	_state_left = seconds
	_winding = seconds
	facing = to_target.normalized()
	marker.radius = Data.pixels(_stats.strike_radius)
	marker.lane = Data.pixels(_stats.strike_speed) * _stats.strike_seconds
	marker.rotation = facing.angle()
	marker.color = WARN_COLOR


func _strike(to_target: Vector2) -> void:
	velocity = facing * Data.pixels(_stats.strike_speed)
	if not _has_hit:
		for victim in _fighters_in(global_position, Data.pixels(_stats.strike_radius), PLAYER_LAYER):
			_has_hit = true
			victim.take_hit(Hit.new(_damage).of("poison"))
	if _state_left > 0.0:
		return
	velocity = Vector2.ZERO
	if angry:
		_leave_fire()
	_strikes_left -= 1
	if _strikes_left > 0:
		_aim(to_target, _stats.again_windup)
	else:
		state = State.CHASE
		_cooldown = _stats.attack_interval


func _leave_fire() -> void:
	var flame := Flame.new()
	flame.setup(target, roundf(_damage * 0.5), Data.pixels(_stats.flame_radius), _stats.flame_grows, _stats.flame_seconds)
	flame.position = position
	died.connect(flame.go_out)
	get_parent().add_child(flame)


func _coil_up() -> void:
	Feel.sound("throw", 0.5)
	state = State.OPEN
	_state_left = 0.0
	var coil := Coil.new()
	coil.setup(target, _damage, Data.pixels(_stats.coil_radius), Data.pixels(_stats.coil_ends), Data.pixels(_stats.coil_width), _stats.coil_windup, _stats.coil_seconds, _coil_closed)
	coil.gap = _way_out(target.global_position)
	coil.gap_size = deg_to_rad(_stats.gap_degrees)
	if angry:
		coil.turn = _stats.gap_turn * (1.0 if randf() < 0.5 else -1.0)
	coil.position = target.global_position
	died.connect(coil.queue_free)
	target.get_parent().add_child(coil)


## Some direction without a wall in the way.
func _way_out(from: Vector2) -> float:
	var angles: Array[float] = []
	var offset := randf() * TAU
	for i in WAYS_OUT:
		angles.append(offset + TAU * i / WAYS_OUT)
	angles.shuffle()
	for angle in angles:
		var end := from + Vector2.from_angle(angle) * (Data.pixels(_stats.coil_radius) + PAST)
		if get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, end, WORLD_LAYER)).is_empty():
			return angle
	return angles[0]


func _coil_closed(caught: bool) -> void:
	if vitals.is_dead():
		return
	if caught:
		target.take_hit(Hit.new(roundf(_damage * _stats.squeeze_damage)))
		state = State.CHASE
		_cooldown = _stats.attack_interval
		return
	Feel.crashed()  # bit its own tail
	state = State.DIZZY
	_state_left = _stats.dizzy_seconds


func _update_vitals(delta: float) -> void:
	_since_strike = 0.0 if state == State.ROLL else _since_strike + delta
	super(delta)


func _move() -> String:
	match state:
		State.WINDUP, State.ROLL:
			return "strike"
		State.OPEN:
			return "hiss"
		State.DIZZY:
			return "dizzy"
	return "strike" if _since_strike < BACK_SECONDS else "sway"


func _move_share(move: String) -> float:
	if move != "strike":
		return super(move)
	match state:
		State.WINDUP:
			return (1.0 - _state_left / _winding) * DRAWN * 0.99
		State.ROLL:
			return lerpf(DRAWN, 1.0, 1.0 - _state_left / _stats.strike_seconds)
	return 1.0
