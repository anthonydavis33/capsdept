extends "res://scripts/game/fighter.gd"
## Chases the player, winds up, then attacks. What it can do comes from its entry in balance.json:
## a tomato swings at the spot in front of it, and an onion keeps its distance and shoots.
## Either can miss.

const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")

enum State { IDLE, CHASE, WINDUP }

const BODY_RADIUS := 12.0
const ELITE_SIZE := 1.35
const SWING_SHOWN := 0.15
const WARN_COLOR := Color(1.0, 0.6, 0.1, 0.35)
const SWING_COLOR := Color(1.0, 0.1, 0.1, 0.8)
const SHOT_COLOR := Color(1.0, 0.35, 0.45)

var state := State.IDLE
var target: Node2D
var find_way: Callable  # (from, to) -> the point to walk to next, from the room
var asleep := 0.0  # seconds before it does anything
var _windup := 0.0
var _cooldown := 0.0
var _swing_shown := 0.0
var _stats: Dictionary
var _max_health: float
var _damage: float


## Call before adding the enemy to the tree.
func setup(kind: String, health_factor: float, elite: bool = false) -> void:
	_stats = Data.balance.enemies[kind]
	_max_health = _stats.stats.max_health * health_factor
	_damage = _stats.stats.attack_damage
	if elite:
		_max_health *= Data.balance.floor.elite_health
		_damage *= Data.balance.floor.elite_damage
		$Sprite.scale = Vector2.ONE * ELITE_SIZE
		$Shadow.scale = Vector2.ONE * ELITE_SIZE
		$DebugLabel.above *= ELITE_SIZE
	_max_health = roundf(_max_health)
	_damage = roundf(_damage)
	$Sprite.texture = load("res://art/characters/%s.png" % kind)


func _ready() -> void:
	_start(_max_health)
	marker.radius = Data.pixels(_stats.swing_radius) if not _shoots() else BODY_RADIUS * 1.8
	marker.visible = false
	died.connect(_burst)


func _burst() -> void:
	var direction := _last_hit.push.normalized() if _last_hit != null else Vector2.ZERO
	Feel.killed(sprite, direction, Color(str(_stats.color)))


func _shoots() -> bool:
	return _stats.has("shot_speed")


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_swing_shown = maxf(_swing_shown - delta, 0.0)
	asleep = maxf(asleep - delta, 0.0)
	velocity = Vector2.ZERO
	if asleep <= 0.0 and is_instance_valid(target):
		var to_target := target.global_position - global_position
		match state:
			State.IDLE:
				if to_target.length() <= Data.pixels(_stats.notice_range) or vitals.health < vitals.max_health:
					state = State.CHASE
			State.CHASE:
				_chase(to_target, delta)
			State.WINDUP:
				_windup -= delta
				if _windup <= 0.0:
					state = State.CHASE
					if _shoots():
						_shoot(to_target.normalized())
					else:
						_swing()
	if _push_left > 0.0:
		velocity = _push_velocity + (Vector2.ZERO if _staggered else velocity)
	move_and_slide()
	marker.visible = state == State.WINDUP or _swing_shown > 0.0
	marker.position = Vector2.ZERO if _shoots() else facing * Data.pixels(_stats.swing_forward)
	marker.color = WARN_COLOR if state == State.WINDUP else SWING_COLOR


func _chase(to_target: Vector2, delta: float) -> void:
	_turn_towards(to_target, _stats.turn_speed, delta)
	var clear := _is_way_clear()
	var speed := Data.pixels(_stats.stats.move_speed)
	if to_target.length() > Data.pixels(_stats.attack_range) or not clear:
		var next: Vector2 = target.global_position if clear else find_way.call(global_position, target.global_position)
		velocity = global_position.direction_to(next) * speed
	elif _cooldown <= 0.0 and facing.dot(to_target.normalized()) > 0.9:
		state = State.WINDUP
		_windup = _stats.windup
		_cooldown = _stats.attack_interval
	elif to_target.length() < Data.pixels(_stats.get("too_close", 0.0)):
		velocity = -to_target.normalized() * speed


## Whether the whole body could walk straight at the target.
func _is_way_clear() -> bool:
	var side := global_position.direction_to(target.global_position).orthogonal() * BODY_RADIUS
	for offset: Vector2 in [side, -side]:
		var sight := PhysicsRayQueryParameters2D.create(global_position + offset, target.global_position + offset, WORLD_LAYER)
		if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty():
			return false
	return true


## Aimed where the target is now, but slow enough to walk out of the way.
func _shoot(direction: Vector2) -> void:
	Feel.sound("throw", 0.7)
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(self, direction, Hit.new(_damage), _stats.shot_speed, _stats.shot_range, PLAYER_LAYER)
	shot.modulate = SHOT_COLOR
	shot.position = position
	get_parent().add_child(shot)


func _swing() -> void:
	Feel.sound("swing", 0.8)
	_swing_shown = SWING_SHOWN
	var centre := global_position + facing * Data.pixels(_stats.swing_forward)
	for victim in _fighters_in(centre, Data.pixels(_stats.swing_radius), PLAYER_LAYER):
		deal(Hit.new(_damage), victim)


func debug_text() -> String:
	return _debug_lines(_stats.stats.move_speed, str(int(_damage)), [] as Array[String])
