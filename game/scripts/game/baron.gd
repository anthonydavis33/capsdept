extends "res://scripts/game/miniboss.gd"
## Shows the whole way he'll roll, bounces off walls included, then rolls it. Stay off the line, and
## hit him while he's dizzy at the end. In between he throws corks. Once he's furious he bounces
## more, and spills burning wine wherever he does.

const PathLine := preload("res://scripts/game/path_line.gd")
const Flame := preload("res://scripts/game/flame.gd")
const Bomb := preload("res://scripts/game/bomb.gd")
const CORK := preload("res://art/effects/cork.png")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const LOCKED_COLOR := Color(1.0, 0.15, 0.1, 0.45)
const ROLL_RADIUS := 22.0  # pixels. A bit more than his body, so he never sticks in a wall.
const LONGEST := 2000.0
const SPIN := 14.0
const DRAWN := 0.5  # of his throw, when the corks fly
const DRAW_SECONDS := 0.35
const THROW_SECONDS := 0.4
const SLUMP_SECONDS := 0.45
const FLOOR_HALF := Vector2(18.0, 9.0) * 32.0

var _line: PathLine
var _way: PackedVector2Array  # in the world. He is on the way to the second one.
var _turn := 0
var _since_corks := THROW_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				_turn += 1
				if _turn % 2 == 1:
					_throw_corks()
					_cooldown = _stats.attack_interval + _stats.cork_seconds
				else:
					_wind_up(to_target)
		State.WINDUP:
			if _state_left > _stats.locked_seconds:
				_aim(to_target)
			else:
				_line.color = LOCKED_COLOR
			if _state_left <= 0.0:
				Feel.sound("dash", 0.6)
				state = State.ROLL
		State.ROLL:
			_keep_rolling(delta)
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _wind_up(to_target: Vector2) -> void:
	state = State.WINDUP
	_state_left = _stats.windup
	marker.radius = 0.0
	_line = PathLine.new()
	_line.width = Data.pixels(_stats.roll_radius) * 2.0
	_line.color = WARN_COLOR
	died.connect(_line.queue_free)
	target.get_parent().add_child(_line)
	_aim(to_target)


func _aim(to_target: Vector2) -> void:
	facing = to_target.normalized()
	_way = _trace(facing, int(_stats.bounces) * (2 if angry else 1))
	_line.points = _way


## Where he'd go, up to the wall after the last bounce. Tiles are square, so walls only face four ways.
func _trace(direction: Vector2, bounces: int) -> PackedVector2Array:
	var points := PackedVector2Array([global_position])
	var shape := CircleShape2D.new()
	shape.radius = ROLL_RADIUS
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = WORLD_LAYER | ENEMY_WALL_LAYER
	var space := get_world_2d().direct_space_state
	var spot := global_position
	for i in bounces + 1:
		query.transform.origin = spot
		query.motion = direction * LONGEST
		var free := space.cast_motion(query)
		query.transform.origin = spot + direction * (LONGEST * free[1] + 1.0)
		query.motion = Vector2.ZERO
		var normal: Vector2 = space.get_rest_info(query).get("normal", -direction)
		normal = Vector2(signf(normal.x), 0) if absf(normal.x) > absf(normal.y) else Vector2(0, signf(normal.y))
		spot += direction * maxf(LONGEST * free[0] - 1.0, 0.0)
		points.append(spot)
		direction = direction.bounce(normal) if direction.dot(normal) < 0.0 else -direction
	return points


func _keep_rolling(delta: float) -> void:
	var travel: float = Data.pixels(_stats.roll_speed) * delta
	while travel > 0.0 and _way.size() > 1:
		var left := global_position.distance_to(_way[1])
		if left > 0.01:
			facing = global_position.direction_to(_way[1])
		global_position = global_position.move_toward(_way[1], travel)
		travel -= left
		if travel >= 0.0:
			_way.remove_at(0)
			Feel.crashed()
			if angry:
				_spill()
	for victim in _fighters_in(global_position, Data.pixels(_stats.roll_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))
	if _way.size() <= 1:
		_line.queue_free()
		state = State.DIZZY
		_state_left = _stats.dizzy_seconds


func _spill() -> void:
	var flame := Flame.new()
	flame.setup(target, roundf(_damage * 0.5), Data.pixels(_stats.flame_radius), _stats.flame_grows, _stats.flame_seconds)
	flame.position = position
	died.connect(flame.go_out)
	get_parent().add_child(flame)


## One at you, the others around you.
func _throw_corks() -> void:
	Feel.sound("throw", 0.8)
	_since_corks = 0.0
	var amount := int(_stats.corks) + (2 if angry else 0)
	var turn := randf() * TAU
	for i in amount:
		var beside := Vector2.ZERO if i == 0 else Vector2.from_angle(turn + TAU * i / (amount - 1)) * Data.pixels(_stats.cork_spread)
		var middle: Vector2 = target.room_centre
		var cork: Bomb = BOMB_SCENE.instantiate()
		cork.position = (target.global_position + beside).clamp(middle - FLOOR_HALF, middle + FLOOR_HALF)
		cork.setup(global_position + Vector2(0, -20), _stats.cork_seconds, Data.pixels(_stats.cork_radius), _cork_lands)
		target.get_parent().add_child(cork)
		cork.get_node("Sprite").texture = CORK


func _cork_lands(centre: Vector2) -> void:
	Feel.sound("explode", 1.3)
	for victim in _fighters_seen_from(centre, centre, Data.pixels(_stats.cork_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(roundf(_damage * _stats.cork_damage)))


func _update_vitals(delta: float) -> void:
	var before := sprite.rotation
	_since_corks += delta
	super(delta)
	if state == State.ROLL:
		_spin_in_place(before + SPIN * delta * (1.0 if facing.x >= 0.0 else -1.0))
	else:
		sprite.position.x = 0.0


## He already pulls his arm back while he waits, so throwing takes no longer than before.
func _draws_back() -> bool:
	return state == State.CHASE and _turn % 2 == 0 and _cooldown < DRAW_SECONDS and is_instance_valid(target) and global_position.distance_to(target.global_position) <= Data.pixels(_stats.attack_range)


func _move() -> String:
	match state:
		State.WINDUP:
			return "tuck"
		State.ROLL:
			return "barrel"
		State.DIZZY:
			return "slump"
	return "throw" if _since_corks < THROW_SECONDS or _draws_back() else super()


func _move_share(move: String) -> float:
	match move:
		"tuck":
			return _windup_share()
		"slump":
			return (_stats.dizzy_seconds - _state_left) / SLUMP_SECONDS
		"throw":
			if _since_corks < THROW_SECONDS:
				return lerpf(DRAWN, 1.0, _since_corks / THROW_SECONDS)
			return (1.0 - _cooldown / DRAW_SECONDS) * DRAWN * 0.99
	return super(move)
