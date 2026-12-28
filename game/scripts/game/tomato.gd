extends "res://scripts/game/enemy.gd"
## Rolls at you in a straight line and can't stop. Step out of the lane and it crashes into the
## wall or a crate, then sits there dizzy and takes extra damage. If it hits you, it doesn't crash.

const LOCKED_COLOR := Color(1.0, 0.15, 0.1, 0.5)
const SPIN := 16.0  # radians per second
const HEAD_ON := -0.5  # how squarely it must hit something to crash rather than glance off
const TOO_LONG := 3.0  # seconds, in case it ever gets stuck
const BALL := Vector2(0, -12)  # its middle while it rolls
const DUST_GAP := 0.09  # seconds

var _direction := Vector2.RIGHT
var _has_hit := false  # one try per roll
var _dust_wait := 0.0
var _started := false  # collisions from before the roll don't count


@onready var _standing: Vector2 = sprite.offset


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				state = State.WINDUP
				_state_left = _stats.windup
		State.WINDUP:
			if _state_left > _stats.locked_seconds:
				facing = to_target.normalized()
				marker.color = WARN_COLOR
			else:
				marker.color = LOCKED_COLOR  # the lane no longer follows you
			_show_lane()
			if _state_left <= 0.0:
				_roll()
		State.ROLL:
			_keep_rolling()
		State.DIZZY:
			if _state_left <= 0.0:
				_rest(_stats.attack_interval)


func _show_lane() -> void:
	var far := global_position + facing * Data.pixels(2000)
	var sight := PhysicsRayQueryParameters2D.create(global_position, far, WORLD_LAYER | ENEMY_WALL_LAYER)
	var wall := get_world_2d().direct_space_state.intersect_ray(sight)
	marker.radius = Data.pixels(_stats.roll_radius)
	marker.lane = global_position.distance_to(wall.position if not wall.is_empty() else far)
	marker.rotation = facing.angle()


func _roll() -> void:
	Feel.sound("dash", 0.7)
	state = State.ROLL
	_state_left = TOO_LONG
	_direction = facing
	_has_hit = false


## Slow enough per frame that it can't skip past anyone.
func _keep_rolling() -> void:
	for i in get_slide_collision_count():
		if _started and get_slide_collision(i).get_normal().dot(_direction) < HEAD_ON:
			_crash()
			return
	_started = true
	if _state_left <= 0.0:
		_crash()
		return
	velocity = _direction * Data.pixels(_stats.roll_speed)
	if _has_hit:
		return
	for victim in _fighters_in(global_position, Data.pixels(_stats.roll_radius), PLAYER_LAYER):
		_has_hit = true
		if victim.take_hit(Hit.new(_damage)) > 0.0:
			_rest(_stats.rest_after_hit)


func _crash() -> void:
	Feel.crashed()
	Feel.effect("dust", self, _direction * 14.0, Color.WHITE, 0.0, 1.5)
	_rest(0.0)
	state = State.DIZZY
	_state_left = _stats.dizzy_seconds


func _rest(seconds: float) -> void:
	state = State.CHASE
	velocity = Vector2.ZERO
	_started = false
	_cooldown = seconds


func take_hit(hit: Hit) -> float:
	if state == State.DIZZY and hit.damage > 0.0:
		hit = hit.stronger(_stats.dizzy_damage_taken)
	return super(hit)


func _update_vitals(delta: float) -> void:
	super(delta)
	# Spins around its middle while rolling.
	var rolling := state == State.ROLL
	sprite.offset = Vector2.ZERO if rolling else _standing
	if rolling:
		sprite.position = BALL * _size
		sprite.rotation += SPIN * delta * (1.0 if _direction.x >= 0.0 else -1.0)
		_dust_wait -= delta
		if _dust_wait <= 0.0:
			_dust_wait = DUST_GAP
			Feel.effect("dust", self, -_direction * 16.0 + Vector2(0, 8))
	else:
		sprite.position.x = 0.0
		sprite.rotation = 0.0


func _move() -> String:
	match state:
		State.WINDUP:
			return "tuck"
		State.ROLL:
			return "ball"
		State.DIZZY:
			return "dizzy"
	return super()


func _move_share(move: String) -> float:
	return _windup_share() if move == "tuck" else super(move)


func debug_text() -> String:
	return super() + ("\nDizzy: takes extra damage" if state == State.DIZZY else "")
