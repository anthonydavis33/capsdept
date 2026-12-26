extends "res://scripts/game/fighter.gd"
## WASD moves, the mouse aims, and neither affects the other.
## Each action reads its numbers from the run, and its effects from its own dish.

const RunState := preload("res://scripts/core/run_state.gd")
const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const SWING_SHOWN := 0.12
const SWING_COLOR := Color(0.5, 0.8, 1.0, 0.6)
const SAFE_COLOR := Color(0.6, 1.6, 2.0, 0.7)
const BUFFER_SECONDS := 0.2
const BUFFERED := ["attack", "secondary", "dodge", "potion"]

var run: RunState
var aim_direction := Vector2.UP
var dodge_wait := 0.0
var blocks := 0  # hits that will do nothing, renewed in every room
var _pressed: Dictionary[String, float] = {}  # recent presses, so one made slightly early still counts
var _held: Dictionary[String, bool] = {}  # only presses made during play, not on the station
var _reload := 0.0
var _swing_wait := 0.0
var _swing_shown := 0.0
var _dash_left := 0.0
var _dash_velocity := Vector2.ZERO
var _dash_touched: Array[Node2D] = []
var _safe_left := 0.0
var _stats: Dictionary = Data.balance.player

@onready var ladle: Sprite2D = $Ladle


## Call before adding the player to the tree.
func setup(state: RunState) -> void:
	run = state


func _ready() -> void:
	_start(run.stat("max_health"))
	marker.radius = Data.pixels(_stats.swing_radius)
	marker.color = SWING_COLOR
	marker.visible = false
	run.cooking.eaten.connect(_on_eaten)
	_on_eaten()


func _on_eaten() -> void:
	vitals.set_max_health(run.stat("max_health"))
	vitals.armor = run.stat("armor")
	vitals.shield = 0.0
	start_room()


func start_room() -> void:
	blocks = int(run.stat("room_block"))


func _unhandled_input(event: InputEvent) -> void:
	for action: String in BUFFERED:
		if event.is_action_pressed(action):
			_pressed[action] = BUFFER_SECONDS
			_held[action] = true


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	run.tick(delta)
	_reload = maxf(_reload - delta, 0.0)
	_swing_wait = maxf(_swing_wait - delta, 0.0)
	_swing_shown = maxf(_swing_shown - delta, 0.0)
	dodge_wait = maxf(dodge_wait - delta, 0.0)
	_safe_left = maxf(_safe_left - delta, 0.0)

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_aim()
	facing = aim_direction
	ladle.rotation = aim_direction.angle()
	if _pressed.has("dodge") and dodge_wait <= 0.0:
		_dodge(direction.normalized() if direction != Vector2.ZERO else aim_direction)
	velocity = direction * Data.pixels(run.stat("move_speed"))
	if _dash_left > 0.0:
		velocity = _dash_velocity
	move_and_slide()
	if _dash_left > 0.0:
		_touch_enemies()
		_dash_left -= delta
		if _dash_left <= 0.0001:
			_dash_left = 0.0
			collision_mask = WORLD_LAYER | ENEMY_LAYER

	if _wants("attack") and _reload <= 0.0:
		_reload = _stats.attack_interval
		_pressed.erase("attack")
		_shoot()
	if _wants("secondary") and _swing_wait <= 0.0:
		_swing_wait = _stats.secondary_interval
		_pressed.erase("secondary")
		_swing()
	if _pressed.erase("potion"):
		_drink()
	for action: String in _pressed.keys():
		_pressed[action] -= delta
		if _pressed[action] <= 0.0:
			_pressed.erase(action)
	marker.visible = _swing_shown > 0.0
	if _safe_left > 0.0:
		sprite.modulate = SAFE_COLOR


func _wants(action: String) -> bool:
	if not Input.is_action_pressed(action):
		_held.erase(action)
	return _pressed.has(action) or _held.has(action)


func _aim() -> void:
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length() > 1.0:
		aim_direction = to_mouse.normalized()


func _attack_hit(dish: String, damage: float) -> Hit:
	var lasting := run.cooking.lasting(dish)
	if randf() * 100.0 < run.stat("crit_chance"):
		damage *= _stats.crit_multiplier
	return Hit.new(damage, run.attack_effects(dish), lasting)


func _shoot() -> void:
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(self, aim_direction, _attack_hit("main_dish", run.stat("attack_damage")),
			_stats.shot_speed, _stats.shot_range, ENEMY_LAYER)
	shot.position = position
	get_parent().add_child(shot)


func _swing() -> void:
	_swing_shown = SWING_SHOWN
	var centre := global_position + aim_direction * Data.pixels(_stats.swing_forward)
	marker.global_position = centre
	for enemy in _fighters_in(centre, Data.pixels(_stats.swing_radius), ENEMY_LAYER):
		var hit := _attack_hit("appetizer", run.stat("secondary_damage"))
		hit.push = aim_direction * Data.pixels(_stats.swing_push)
		deal(hit, enemy)


## A dash that nothing can hit at first and that goes through enemies.
func _dodge(direction: Vector2) -> void:
	_pressed.erase("dodge")
	dodge_wait = maxf(run.stat("dodge_cooldown"), _stats.dodge_min_cooldown)
	_safe_left = run.stat("dodge_safety")
	_dash_left = _stats.dodge_seconds
	_dash_velocity = direction * Data.pixels(run.stat("dodge_distance")) / _dash_left
	_dash_touched.clear()
	collision_mask = WORLD_LAYER
	vitals.heal(run.stat("dodge_heal"))


## Dessert effects land on enemies the dash passes through.
func _touch_enemies() -> void:
	var effects := run.cooking.effects("dessert")
	if effects.is_empty():
		return
	for enemy in _fighters_in(global_position, Data.pixels(_stats.dodge_touch_radius), ENEMY_LAYER):
		if enemy not in _dash_touched:
			_dash_touched.append(enemy)
			deal(Hit.new(0.0, effects, run.cooking.lasting("dessert")), enemy)


## Does nothing, and keeps the potion, if it would be wasted.
func _drink() -> void:
	var useful := vitals.health < vitals.max_health or run.stat("potion_shield") > vitals.shield or not run.cooking.effects("drink").is_empty()
	if useful and run.use_potion():
		vitals.heal(run.stat("potion_heal"))
		vitals.shield = maxf(vitals.shield, run.stat("potion_shield"))


func take_hit(hit: Hit) -> float:
	if _safe_left > 0.0:
		return 0.0
	if blocks > 0 and hit.damage > 0.0:
		blocks -= 1
		return 0.0
	return super(hit)


func debug_text() -> String:
	var text := _debug_lines(run.stat("move_speed"),
			"%d / %d" % [roundi(run.stat("attack_damage")), roundi(run.stat("secondary_damage"))], [] as Array[String])
	var shots := run.attack_effects("main_dish")
	var swings := run.attack_effects("appetizer")
	if not shots.is_empty():
		text += "\nShots: " + _effect_names(shots)
	if not swings.is_empty():
		text += "\nSwings: " + _effect_names(swings)
	return text
