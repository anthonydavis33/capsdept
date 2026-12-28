extends "res://scripts/game/enemy.gd"
## Throws itself in a curve that passes through where you stand, and comes back on the other side.
## The whole way is shown. Dodge it twice, then hit it where it lands.

const PathLine := preload("res://scripts/game/path_line.gd")
const CORNERS := 28
const HEIGHT := 14.0
const SPIN := 16.0
const SLUMP_SECONDS := 0.4

var _line: PathLine
var _from := Vector2.ZERO
var _way := Vector2.RIGHT
var _length := 0.0
var _bend := 1.0
var _has_hit := false  # on this half of the way
var _halfway := false


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				_aim(to_target)
		State.WINDUP:
			if _state_left <= 0.0:
				Feel.sound("dash", 1.2)
				state = State.ROLL
				_state_left = _stats.flight_seconds
				_has_hit = false
				_halfway = false
		State.ROLL:
			_fly()
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _aim(to_target: Vector2) -> void:
	state = State.WINDUP
	_state_left = _stats.windup
	facing = to_target.normalized()
	_from = global_position
	_way = facing
	_length = to_target.length()
	_bend = 1.0 if randf() < 0.5 else -1.0
	marker.radius = 0.0
	_line = PathLine.new()
	_line.width = Data.pixels(_stats.flight_radius) * 2.0
	_line.color = WARN_COLOR
	var points := PackedVector2Array()
	for i in CORNERS + 1:
		points.append(spot_at(float(i) / CORNERS))
	tree_exiting.connect(_line.queue_free)
	target.get_parent().add_child(_line)
	_line.points = points


## Where it is after a share of the flight. Halfway is where you stood.
func spot_at(share: float) -> Vector2:
	return _from + _way * _length * (1.0 - cos(TAU * share)) / 2.0 + _way.orthogonal() * _bend * Data.pixels(_stats.curve_width) * sin(TAU * share)


func _fly() -> void:
	var share := clampf(1.0 - _state_left / _stats.flight_seconds, 0.0, 1.0)
	global_position = spot_at(share)
	if share >= 0.55 and not _halfway:
		_halfway = true
		_has_hit = false
	if not _has_hit:
		for victim in _fighters_in(global_position, Data.pixels(_stats.flight_radius), PLAYER_LAYER):
			_has_hit = true
			victim.take_hit(Hit.new(_damage))
	if _state_left <= 0.0:
		global_position = _from
		if is_instance_valid(_line):
			_line.queue_free()
		state = State.OPEN
		_state_left = _stats.land_seconds


## In the air nothing is in its way, and it comes back to where it was.
func _make_room() -> void:
	if state == State.ROLL:
		collision_mask = 0
		velocity = Vector2.ZERO
	else:
		super()


## It would miss its own line otherwise.
func _physics_process(delta: float) -> void:
	if state == State.WINDUP:
		_push_left = 0.0
		_slide_left = 0.0
	super(delta)


func is_weak() -> bool:
	return state == State.OPEN


func _update_vitals(delta: float) -> void:
	super(delta)
	if state == State.ROLL:
		_spin_in_place(sprite.rotation + SPIN * delta * _bend)
		sprite.position.y -= HEIGHT
	else:
		sprite.rotation = 0.0
		sprite.position.x = 0.0


func _move() -> String:
	return "slump" if state == State.OPEN else super()


func _move_share(move: String) -> float:
	return (_stats.land_seconds - _state_left) / SLUMP_SECONDS if move == "slump" else super(move)
