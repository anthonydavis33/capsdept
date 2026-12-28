extends "res://scripts/game/enemy.gd"
## Pushes a date ball that grows as it goes and stops every hit from the front. Those hits wear the
## ball down, so stop it early. Once it's big enough the Scarab lets it roll at you: hit the ball to
## send it back. Without a ball it's defenceless.

const DateBall := preload("res://scripts/game/date_ball.gd")
const FALL_SECONDS := 0.3
const AHEAD := 20.0  # pixels from the Scarab to the middle of its ball

var ball := 0.0  # how big it is, up to 1. 0 without one.
var _rolled := 0.0
var _look := Node2D.new()


func _ready() -> void:
	super()
	_look.draw.connect(func() -> void:
		if ball > 0.0:
			DateBall.paint(_look, ball_radius(_stats, ball), _rolled))
	add_child(_look)
	_new_ball()


func _new_ball() -> void:
	ball = _stats.ball_starts


static func ball_radius(rules: Dictionary, size: float) -> float:
	return Data.pixels(lerpf(rules.ball_radius[0], rules.ball_radius[1], size))


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			var close := _approach(to_target, delta)
			if close and ball < _stats.ball_ready:
				velocity = to_target.normalized() * _speed() * (0.0 if to_target.length() < Data.pixels(200) else 1.0)
				ball = minf(ball + _stats.ball_grows * delta, 1.0)  # also grows it on the spot
			elif close:
				state = State.WINDUP
				_state_left = _stats.windup
				facing = to_target.normalized()
				marker.radius = ball_radius(_stats, ball)
				marker.lane = Data.pixels(_stats.attack_range) * 1.4
				marker.rotation = facing.angle()
				marker.color = WARN_COLOR
		State.WINDUP:
			if _state_left <= 0.0:
				_let_roll()
		State.OPEN, State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval
				_new_ball()


func _let_roll() -> void:
	Feel.sound("throw", 0.5)
	var rolling: DateBall = spawn.call("date_ball", global_position + facing * AHEAD)
	rolling.roll(self, facing, ball, _stats, _damage)
	died.connect(rolling.wither)
	ball = 0.0
	state = State.OPEN
	_state_left = _stats.empty_seconds


## Its own ball came back, or the one it pushed broke.
func get_dizzy() -> void:
	if vitals.is_dead():
		return
	ball = 0.0
	state = State.DIZZY
	_state_left = _stats.dizzy_seconds


func _blocks(hit: Hit) -> bool:
	if ball <= 0.0 or not hit.from.is_finite():
		return false
	return absf(facing.angle_to(hit.from - global_position)) <= deg_to_rad(_stats.guard_degrees / 2.0)


func take_hit(hit: Hit) -> float:
	if state == State.DIZZY and hit.damage > 0.0:
		hit = hit.stronger(_stats.dizzy_damage_taken)
	var worn: float = hit.damage / _stats.ball_health if _blocks(hit) else 0.0
	var done := super(hit)
	if worn > 0.0:
		ball -= worn
		if ball <= 0.0:
			Feel.crashed()
			get_dizzy()
	return done


func is_weak() -> bool:
	return ball <= 0.0


func _update_vitals(delta: float) -> void:
	super(delta)
	if ball > 0.0 and velocity != Vector2.ZERO:
		var walked := velocity.length() * delta
		_rolled += walked / ball_radius(_stats, ball)
		ball = minf(ball + _stats.ball_grows * walked / Data.TILE_PIXELS, 1.0)
	_look.position = facing * (AHEAD + ball_radius(_stats, maxf(ball, 0.0)) * 0.4)
	_look.show_behind_parent = facing.y < -0.2
	_look.queue_redraw()


## Falls on its back, kicks, and is back on its feet just in time.
func _move() -> String:
	if state != State.DIZZY:
		return super()
	var over: float = _stats.dizzy_seconds - _state_left
	return "fall" if minf(over, _state_left) < FALL_SECONDS else "kick"


func _move_share(move: String) -> float:
	return minf(_stats.dizzy_seconds - _state_left, _state_left) / FALL_SECONDS if move == "fall" else super(move)


func debug_text() -> String:
	return super() + "\nBall %d%%" % roundi(ball * 100.0)
