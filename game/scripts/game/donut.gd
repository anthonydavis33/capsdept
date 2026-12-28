extends "res://scripts/game/enemy.gd"
## Rolls straight on and bounces off walls, faster every time, until it's dizzy. Shots from the
## front or behind fly through its hole, so shoot it from the side.

const AHEAD := Color(1.0, 0.6, 0.1, 0.8)
const AHEAD_LENGTH := 70.0
const TURN := 100.0  # pixels it rolls per turn
const SLUMP_SECONDS := 0.4

var bounced := 0
var _turned := 0.0  # how often it went round


func lets_through(direction: Vector2) -> bool:
	return state != State.DIZZY and absf(facing.dot(direction)) >= cos(deg_to_rad(_stats.hole_degrees / 2.0))


func roll_speed() -> float:
	return Data.pixels(_stats.roll_speed) * pow(_stats.faster_per_bounce, bounced)


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				state = State.WINDUP
				_state_left = _stats.windup
				facing = to_target.normalized()
				marker.radius = Data.pixels(_stats.roll_radius)
				marker.lane = Data.pixels(_stats.attack_range)
				marker.rotation = facing.angle()
				marker.color = WARN_COLOR
		State.WINDUP:
			if _state_left <= 0.0:
				bounced = 0
				state = State.ROLL
		State.ROLL:
			velocity = facing * roll_speed()
			_turned += velocity.length() * delta / TURN
			for victim in _fighters_in(global_position, Data.pixels(_stats.roll_radius), PLAYER_LAYER):
				victim.take_hit(Hit.new(_damage))
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.ROLL and get_slide_collision_count() > 0 and not is_queued_for_deletion():
		_bounce(get_slide_collision(0).get_normal())


## Tiles are square, so walls only face four ways.
func _bounce(normal: Vector2) -> void:
	normal = Vector2(signf(normal.x), 0) if absf(normal.x) > absf(normal.y) else Vector2(0, signf(normal.y))
	if facing.dot(normal) >= 0.0:
		return
	bounced += 1
	facing = facing.bounce(normal)
	Feel.sound("block", 0.7 + 0.1 * bounced)
	if bounced >= int(_stats.bounces):
		Feel.crashed()
		state = State.DIZZY
		_state_left = _stats.dizzy_seconds


func take_hit(hit: Hit) -> float:
	if state == State.DIZZY and hit.damage > 0.0:
		hit = hit.stronger(_stats.dizzy_damage_taken)
	return super(hit)


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.rotation = 0.1 * sin(_state_left * 9.0) if state == State.DIZZY else 0.0
	queue_redraw()


func _move() -> String:
	match state:
		State.ROLL:
			return "roll"
		State.DIZZY:
			return "slump"
	return super()


func _move_share(move: String) -> float:
	match move:
		"roll":
			return fmod(_turned, 1.0)
		"slump":
			return (_stats.dizzy_seconds - _state_left) / SLUMP_SECONDS
	return super(move)


## Where it's going next, since that changes at every wall.
func _draw() -> void:
	if state == State.ROLL:
		for i in 3:
			var tip := facing * (AHEAD_LENGTH * (i + 1) / 3.0 + 8.0)
			var side := facing.orthogonal() * 7.0
			draw_polyline([tip - facing * 8.0 + side, tip, tip - facing * 8.0 - side], AHEAD, 3.0)


func pips() -> int:
	return int(_stats.bounces) - bounced if state == State.ROLL else 0
