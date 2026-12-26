extends "res://scripts/game/fighter.gd"
## What every enemy shares: noticing the player, finding a way there, being elite and dying.
## Each kind has its own script (tomato.gd, onion.gd) with one mechanic to learn, a scene with the
## same name, and numbers in balance.json. Every attack is shown first, and can miss.

enum State { IDLE, CHASE, WINDUP, ROLL, DIZZY }

const BODY_RADIUS := 12.0
const ELITE_SIZE := 1.35
const APART_SPEED := 60.0  # pixels per second
const WARN_COLOR := Color(1.0, 0.6, 0.1, 0.35)

var state := State.IDLE
var target: Node2D
var find_way: Callable  # (from, to) -> the point to walk to next, from the room
var asleep := 0.0  # seconds before it does anything
var _state_left := 0.0  # seconds until a wind-up or dizziness ends
var _cooldown := 0.0
var _stats: Dictionary
var _max_health: float
var _damage: float
var _size := 1.0


## Call before adding the enemy to the tree.
func setup(kind: String, health_factor: float, elite: bool = false) -> void:
	_stats = Data.balance.enemies[kind]
	_max_health = _stats.stats.max_health * health_factor
	_damage = _stats.stats.attack_damage
	if elite:
		_max_health *= Data.balance.floor.elite_health
		_damage *= Data.balance.floor.elite_damage
		_size = ELITE_SIZE
	_max_health = roundf(_max_health)
	_damage = roundf(_damage)
	_cooldown = randf_range(0.0, _stats.attack_interval)  # so a group doesn't act as one


func _ready() -> void:
	_start(_max_health)
	marker.visible = false
	_set_size(_size)
	died.connect(_burst)


func _set_size(size: float) -> void:
	sprite.scale = Vector2.ONE * size
	$Shadow.scale = Vector2.ONE * size
	$DebugLabel.above = 30.0 * size + 10.0


func _burst() -> void:
	var direction := _last_hit.push.normalized() if _last_hit != null else Vector2.ZERO
	Feel.killed(sprite, direction, Color(str(_stats.color)))


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	asleep = maxf(asleep - delta, 0.0)
	velocity = Vector2.ZERO
	if asleep <= 0.0 and is_instance_valid(target):
		var to_target := target.global_position - global_position
		_state_left = maxf(_state_left - delta, 0.0)
		if state == State.CHASE:
			_cooldown = maxf(_cooldown - delta, 0.0)
		if state != State.IDLE:
			_act(to_target, delta)
		elif to_target.length() <= Data.pixels(_stats.notice_range) or vitals.health < vitals.max_health:
			state = State.CHASE
	if _push_left > 0.0 and state != State.ROLL:
		velocity = _push_velocity + (Vector2.ZERO if _staggered else velocity)
	_make_room()
	move_and_slide()
	marker.visible = state == State.WINDUP


## Enemies that ended up in each other drift apart.
func _make_room() -> void:
	collision_mask = WORLD_LAYER | ENEMY_WALL_LAYER
	if state == State.ROLL:
		return
	var inside := _enemies_inside()
	if inside.is_empty():
		collision_mask |= ENEMY_LAYER
	for other in inside:
		var away := other.global_position.direction_to(global_position)
		velocity += APART_SPEED * (away if away != Vector2.ZERO else Vector2.from_angle(randf() * TAU))


## What this kind of enemy does each frame once it has noticed the player.
func _act(_to_target: Vector2, _delta: float) -> void:
	pass


func _speed() -> float:
	return Data.pixels(_stats.stats.move_speed)


## Walks to where it can attack from. Returns true once it's there and ready.
func _approach(to_target: Vector2, delta: float) -> bool:
	_turn_towards(to_target, _stats.turn_speed, delta)
	var clear := _is_way_clear()
	if to_target.length() > Data.pixels(_stats.attack_range) or not clear:
		var next: Vector2 = target.global_position if clear else find_way.call(global_position, target.global_position)
		velocity = global_position.direction_to(next) * _speed()
		return false
	if to_target.length() < Data.pixels(_stats.too_close):
		velocity = -to_target.normalized() * _speed()
	return _cooldown <= 0.0


## Whether the whole body could walk straight at the target.
func _is_way_clear() -> bool:
	var side := global_position.direction_to(target.global_position).orthogonal() * BODY_RADIUS
	for offset: Vector2 in [side, -side]:
		var sight := PhysicsRayQueryParameters2D.create(global_position + offset, target.global_position + offset, WORLD_LAYER)
		if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty():
			return false
	return true


func debug_text() -> String:
	var lines := "%d / %d" % [ceili(vitals.health), roundi(vitals.max_health)]
	if not vitals.active_effects().is_empty():
		lines += "\n" + _effect_names(vitals.active_effects())
	return lines
