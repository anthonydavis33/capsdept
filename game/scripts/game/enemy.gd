extends "res://scripts/game/fighter.gd"
## What every enemy shares: noticing the player, finding a way there, being elite and dying.
## Each kind has its own script (such as tomato.gd) with one mechanic to learn, a scene with the
## same name, and numbers in balance.json. Every attack is shown first, and can miss.

enum State { IDLE, CHASE, WINDUP, ROLL, DIZZY, OPEN }

const BODY_RADIUS := 12.0
const ELITE_SIZE := 1.35
const ENEMIES := "enemies"
const HEDGE := "hedge"  # only in the player's way
const FROZEN_COLOR := Color(0.55, 0.9, 1.6)
const PROTECTED_COLOR := Color(0.85, 0.65, 1.35)
const FLEE_LOOK := 48.0  # pixels ahead that must be free
const Overhead := preload("res://scripts/game/overhead.gd")
const APART_SPEED := 60.0  # pixels per second
const WARN_COLOR := Color(1.0, 0.6, 0.1, 0.35)

signal left  # got away alive
signal announced(text: String)  # something the player should know

var state := State.IDLE
var target: Node2D
var find_way: Callable  # (from, to) -> the point to walk to next, from the room
var spawn: Callable  # (kind, where) -> a new enemy in the room
var steal: Callable  # () -> an item from the bag, or ""
var far_spot: Callable  # () -> a spot by the walls, far from the player
var carrying := ""  # a stolen item, dropped when it dies
var find_food: Callable  # () -> the ingredients on the floor of the room
var eaten: Array[String] = []  # items, dropped when it dies
var asleep := 0.0  # seconds before it does anything
var _state_left := 0.0  # seconds until a wind-up or dizziness ends
var _cooldown := 0.0
var _stats: Dictionary
var _max_health: float
var _damage: float
var _size := 1.0
var _kind: String
var _moves: Dictionary  # its animations, if it has any
var _move_shown := ""
var _move_time := 0.0
var _stride := 0.0  # how far it is through a step
var _health_factor := 1.0
var _fleeing := Vector2.ZERO
var _shown_for := 1.0  # how long the marker shows this attack
var _stuck_left := 0.0  # seconds. It can still attack.
var _scared_left := 0.0
var _scared_of := Vector2.ZERO
var _tipsy_left := 0.0
var _tipsy_rules: Dictionary
var _bump: Callable  # (enemy)
var _bump_wait := 0.0
var _quick := 1.0  # walks and gets ready for the next attack this much faster
var _stunned_left := 0.0
var _blind_left := 0.0
var _frozen_left := 0.0
var _warm_left := 0.0  # can't freeze again yet
var _slide_left := 0.0
var _slide_velocity := Vector2.ZERO
var _slide_crash: Callable  # (enemy), when it slides into a wall


## Call before adding the enemy to the tree.
func setup(kind: String, health_factor: float, elite: bool = false) -> void:
	_kind = kind
	_stats = Data.balance.enemies[kind]
	_moves = Data.moves.get(kind, {})
	if _stats.get("always_same", false):  # neither depth nor elite rooms change it
		health_factor = 1.0
		elite = false
	_health_factor = health_factor
	_max_health = _stats.stats.max_health * health_factor
	_damage = _stats.stats.attack_damage
	if elite:
		_max_health *= Data.balance.floor.elite_health
		_damage *= Data.balance.floor.elite_damage
		_size = ELITE_SIZE
	_max_health = roundf(_max_health)
	_damage = roundf(_damage)
	_cooldown = randf_range(0.0, _stats.attack_interval)  # so a group doesn't act as one


## For the harder dungeons. How long it shows an attack never changes.
func toughen(damage: float, quick: float) -> void:
	_damage = roundf(_damage * damage)
	_quick = quick


func _ready() -> void:
	add_to_group(ENEMIES)
	for hedge in get_tree().get_nodes_in_group(HEDGE):
		add_collision_exception_with(hedge)
	_start(_max_health)
	marker.visible = false
	for move: Dictionary in _moves.values():
		sprite.vframes += int(move.frames)
	_set_size(_size)
	died.connect(_burst)
	var overhead := Overhead.new()
	overhead.with_bar = _has_bar()
	add_child(overhead)


## Over its head.
func _has_bar() -> bool:
	return true


## A good moment to hit it. Shown as stars.
func is_weak() -> bool:
	return state == State.DIZZY


## Layers or the like that are left, shown as dots.
func pips() -> int:
	return 0


## How far it is with something you should stop, from 0 to 1, or -1.
func progress() -> float:
	return -1.0


func _set_size(size: float) -> void:
	sprite.scale = Vector2.ONE * size
	$Shadow.scale = Vector2.ONE * size
	$DebugLabel.above = 30.0 * size + 10.0


## For whatever rolls or spins: turns the picture round its middle instead of its feet.
func _spin_in_place(angle: float) -> void:
	var middle := sprite.offset * sprite.scale
	sprite.rotation = angle
	sprite.position = middle - middle.rotated(angle)


func _burst() -> void:
	var direction := _last_hit.push.normalized() if _last_hit != null else Vector2.ZERO
	Feel.killed(sprite, direction, Color(str(_stats.color)))


## What it always drops, or "" if it drops nothing at all.
func ingredient() -> String:
	return _stats.get("ingredient", "")


## Dies along with whatever made it.
func wither() -> void:
	vitals.kill()


func stick(seconds: float) -> void:
	_stuck_left = maxf(_stuck_left, seconds)


## Does nothing at all for a moment. An attack it was showing goes on after that.
func stun(seconds: float) -> void:
	asleep = maxf(asleep, seconds)
	_stunned_left = maxf(_stunned_left, seconds)


func is_stunned() -> bool:
	return _stunned_left > 0.0


## Can't see the player, so it wanders about. An attack that has already started goes on.
func lose_sight(seconds: float) -> void:
	_blind_left = maxf(_blind_left, seconds)


## Whether a gingerbread player fools it right now.
func falls_for_decoys() -> bool:
	return state in [State.IDLE, State.CHASE]


## Bigger from now on.
func swell(times: float) -> void:
	_size *= times
	_set_size(_size)


func is_stuck() -> bool:
	return _stuck_left > 0.0


## Runs from a spot instead of attacking. An attack that has already started goes on.
func scare(spot: Vector2, seconds: float) -> void:
	if _speed() > 0.0:
		_scared_of = spot
		_scared_left = maxf(_scared_left, seconds)


## Staggers at the nearest other enemy instead of attacking, and bumps into it.
func make_tipsy(seconds: float, rules: Dictionary, bump: Callable) -> void:
	if _speed() > 0.0 and collision_layer & ENEMY_LAYER:
		_tipsy_left = maxf(_tipsy_left, seconds)
		_tipsy_rules = rules
		_bump = bump


func is_tipsy() -> bool:
	return _tipsy_left > 0.0


## Slides on until it hits a wall or the time is up.
func slide(slip: Vector2, seconds: float, crash: Callable) -> void:
	_slide_velocity = slip
	_slide_left = seconds
	_slide_crash = crash


func _is_gone() -> bool:
	return vitals.is_dead()


func _is_protected() -> bool:
	return get_tree().get_nodes_in_group("protectors").any(func(other: Node) -> bool: return other.covers(self))


## Whether a guard stops this hit. It still pushes.
func _blocks(_hit: Hit) -> bool:
	return false


func take_hit(hit: Hit) -> float:
	vitals.protected = _is_protected()
	if _blocks(hit):
		hit = hit.times(hit.through) if hit.through > 0.0 else hit.blocked()
		Feel.blocked(self)
	elif vitals.protected and hit.damage > 0.0:
		Feel.blocked(self)
	return super(hit)


## Dies right away if it has less than this share of its health left.
func finish(share: float) -> void:
	if not vitals.is_dead() and not _is_protected() and vitals.health <= vitals.max_health * share * _finish_share():
		Feel.sound("heavy_hit", 1.4)
		vitals.kill()


func _finish_share() -> float:
	return 1.0


## Chill slows it down, more with every stack. With all of them it freezes solid for a moment.
func _chill(delta: float) -> void:
	_frozen_left = maxf(_frozen_left - delta, 0.0)
	_warm_left = maxf(_warm_left - delta, 0.0)
	var rules: Dictionary = Data.balance.effects.chill
	if vitals.stacks("chill") >= int(rules.max_stacks) and _warm_left <= 0.0 and _can_freeze():
		vitals.end_effect("chill")
		_frozen_left = rules.freeze_seconds
		_warm_left = rules.freeze_seconds + rules.warm_seconds
		Feel.sound("block", 1.5)


func _can_freeze() -> bool:
	return true


func is_frozen() -> bool:
	return _frozen_left > 0.0


## 1 is its normal speed.
func _pace() -> float:
	return 1.0 - vitals.stacks("chill") * Data.balance.effects.chill.slow


## Which of its animations it shows now. It stands still in one it doesn't have.
func _move() -> String:
	return "walk" if velocity != Vector2.ZERO else "idle"


## How far that is, from 0 to 1. Those with `pixels` go with its steps, the others loop.
func _move_share(move: String) -> float:
	return _stride if _moves[move].has("pixels") else fmod(_move_time / _moves[move].seconds, 1.0)


## How much of a wind-up is over.
func _windup_share() -> float:
	return clampf(1.0 - _state_left / _stats.windup, 0.0, 1.0)


func _animate(delta: float) -> void:
	if is_frozen():
		return
	sprite.position.y = 0.0  # no need to hop
	var move := _move()
	_move_time = _move_time + delta if move == _move_shown else 0.0
	_move_shown = move
	if not _moves.has(move):
		return
	if _moves[move].has("pixels"):
		_stride = fmod(_stride + velocity.length() * delta / (_moves[move].pixels * _size), 1.0)
	sprite.frame = move_frame(_kind, move, _move_share(move), facing)


func _update_vitals(delta: float) -> void:
	var before := sprite.frame
	super(delta)
	if is_frozen():
		sprite.frame = before
	if not _moves.is_empty():
		_animate(delta)
	if is_frozen() and _flash <= 0.0:
		sprite.modulate = FROZEN_COLOR
	if vitals.protected and _flash <= 0.0:
		sprite.modulate *= PROTECTED_COLOR


func _physics_process(delta: float) -> void:
	vitals.protected = _is_protected()
	_update_vitals(delta)
	if _is_gone():
		return
	_chill(delta)
	asleep = maxf(asleep - delta, 0.0)
	_stunned_left = maxf(_stunned_left - delta, 0.0)
	velocity = Vector2.ZERO
	if asleep <= 0.0 and not is_frozen() and is_instance_valid(target):
		var to_target := target.global_position - global_position
		_state_left = maxf(_state_left - delta, 0.0)
		if state == State.CHASE:
			_cooldown = maxf(_cooldown - delta * _quick * _pace(), 0.0)
		if _tipsy_left > 0.0 and state in [State.IDLE, State.CHASE]:
			state = State.CHASE
			_stagger(delta)
		elif _scared_left > 0.0 and state in [State.IDLE, State.CHASE]:
			state = State.CHASE
			velocity = _way_from(_scared_of) * _speed()
			_turn_towards(velocity, _stats.turn_speed if _stats.has("turn_speed") else 8.0, delta)
		elif _blind_left > 0.0 and state in [State.IDLE, State.CHASE]:
			_look_around(delta)
		elif state != State.IDLE:
			_act(to_target, delta)
		elif to_target.length() <= Data.pixels(_stats.notice_range) or vitals.health < vitals.max_health:
			state = State.CHASE
	if state != State.ROLL:  # a roll goes as far as it showed
		velocity *= _pace()
	if _push_left > 0.0 and state != State.ROLL:
		velocity = _push_velocity + (Vector2.ZERO if _staggered else velocity)
	_stuck_left = maxf(_stuck_left - delta, 0.0)
	_scared_left = maxf(_scared_left - delta, 0.0)
	_blind_left = maxf(_blind_left - delta, 0.0)
	_tipsy_left = maxf(_tipsy_left - delta, 0.0)
	sprite.skew = 0.4 * sin(_tipsy_left * 8.0)
	_slide_left = maxf(_slide_left - delta, 0.0)
	if collision_layer & ENEMY_LAYER:  # nothing on the floor holds it underground
		if _stuck_left > 0.0:
			velocity = Vector2.ZERO
		elif _slide_left > 0.0:
			velocity = _slide_velocity
	_make_room()
	move_and_slide()
	if _slide_left > 0.0:
		_check_slide()
	if state == State.WINDUP:
		if not marker.visible or _state_left > _shown_for:
			_shown_for = _state_left + delta
		marker.share = 1.0 - _state_left / _shown_for
	marker.visible = state == State.WINDUP


func _look_around(delta: float) -> void:
	velocity = _free_way(facing.rotated(1.2 * sin(_step * 2.0 + get_instance_id() % 7))) * _speed() * 0.4
	_turn_towards(velocity, 4.0, delta)


func _stagger(delta: float) -> void:
	_bump_wait = maxf(_bump_wait - delta, 0.0)
	var nearest: Node2D = null
	for other: Node2D in get_tree().get_nodes_in_group(ENEMIES):
		if other == self or not other.collision_layer & ENEMY_LAYER or other.vitals.is_dead():
			continue
		if nearest == null or global_position.distance_to(other.global_position) < global_position.distance_to(nearest.global_position):
			nearest = other
	var way := facing if nearest == null else global_position.direction_to(nearest.global_position)
	velocity = way.rotated(0.9 * sin(_tipsy_left * 6.0)) * _speed()
	if nearest != null and _bump_wait <= 0.0 and global_position.distance_to(nearest.global_position) <= Data.pixels(_tipsy_rules.touch):
		_bump_wait = _tipsy_rules.wait
		_bump.call(nearest)


func _check_slide() -> void:
	for i in get_slide_collision_count():
		var bump := get_slide_collision(i)
		if bump.get_collider() is not CharacterBody2D and bump.get_normal().dot(_slide_velocity.normalized()) < -0.5:
			_slide_left = 0.0
			_slide_crash.call(self)
			return


## Enemies that ended up in each other drift apart.
func _make_room() -> void:
	collision_mask = WORLD_LAYER | ENEMY_WALL_LAYER
	if state == State.ROLL:
		return
	var inside: Array[Node2D] = _enemies_inside().filter(func(other: Node2D) -> bool: return not other.is_in_group(HEDGE))
	if inside.is_empty():
		collision_mask |= ENEMY_LAYER
	for other in inside:
		var away := other.global_position.direction_to(global_position)
		velocity += APART_SPEED * (away if away != Vector2.ZERO else Vector2.from_angle(randf() * TAU))


## What this kind of enemy does each frame once it has noticed the player.
func _act(_to_target: Vector2, _delta: float) -> void:
	pass


func _speed() -> float:
	return Data.pixels(_stats.stats.move_speed) * _quick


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


## The best free direction away from a spot. Prefers the last one, so it doesn't dither.
func _way_from(spot: Vector2) -> Vector2:
	return _free_way(spot.direction_to(global_position))


func _free_way(wanted: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -INF
	for i in DIRECTIONS:
		var direction := Vector2.from_angle(TAU * i / DIRECTIONS)
		var blocked := test_move(global_transform, direction * FLEE_LOOK)  # with its whole body
		var score := direction.dot(wanted) + 0.4 * direction.dot(_fleeing) - (2.0 if blocked else 0.0)
		if score > best_score:
			best_score = score
			best = direction
	_fleeing = best
	return best


## Whether the whole body could walk straight at the target.
func _is_way_clear() -> bool:
	var side := global_position.direction_to(target.global_position).orthogonal() * BODY_RADIUS
	for offset: Vector2 in [side, -side]:
		var sight := PhysicsRayQueryParameters2D.create(global_position + offset, target.global_position + offset, WORLD_LAYER | ENEMY_WALL_LAYER)
		if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty():
			return false
	return true


func debug_text() -> String:
	var lines := "%d / %d" % [ceili(vitals.health), roundi(vitals.max_health)]
	if not vitals.active_effects().is_empty():
		lines += "\n" + _effect_names(vitals.active_effects())
	return lines
