extends "res://scripts/game/fighter.gd"
## WASD moves, the mouse aims, and neither affects the other.
## Each action reads its numbers from the run, and its effects from its own dish. What an attack
## does comes from its weapon in weapons.json: one function here per "kind".

const RunState := preload("res://scripts/core/run_state.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Lid := preload("res://scripts/game/lid.gd")
const Bomb := preload("res://scripts/game/bomb.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const LID_SCENE := preload("res://scenes/lid.tscn")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const PRIMARY := "main_dish"
const SECONDARY := "appetizer"
const BLINK_SECONDS := 0.06
const SWING_ARC := 1.2  # radians to each side
const SECONDARY_SHOWN := 0.25
const FLOOR_HALF := Vector2(13.4, 7.4)  # tiles from the middle of the room that a bomb can reach
const CHEST := Vector2(0, -12)  # where shots seem to come from. Positions are at the feet.
const SWING_SHOWN := 0.12
const SWING_COLOR := Color(0.5, 0.8, 1.0, 0.6)
const SAFE_COLOR := Color(0.6, 1.6, 2.0, 0.7)
const BUFFER_SECONDS := 0.2
const BUFFERED := ["attack", "secondary", "dodge", "potion"]

var run: RunState
var aim_direction := Vector2.UP
var dodge_wait := 0.0
var room_centre := Vector2.ZERO
var blocks := 0  # hits that will do nothing, renewed in every room
var _pressed: Dictionary[String, float] = {}  # recent presses, so one made slightly early still counts
var _held: Dictionary[String, bool] = {}  # only presses made during play, not on the station
var _reload := 0.0
var _secondary_wait := 0.0
var _swing_shown := 0.0
var _secondary_shown := 0.0  # it's in hand for a moment after using it
var _charge_left := 0.0
var _charge_velocity := Vector2.ZERO
var _charge_touched: Array[Node2D] = []
var _lid: Lid  # can't throw another until this one is back
var _dash_left := 0.0
var _dash_velocity := Vector2.ZERO
var _dash_touched: Array[Node2D] = []
var _safe_left := 0.0
var _hurt_safe := 0.0  # after getting hurt, so a group can't hit you all at once
var _stats: Dictionary = Data.balance.player

@onready var held: Sprite2D = $Weapon


## Call before adding the player to the tree.
func setup(state: RunState) -> void:
	run = state


func _ready() -> void:
	_start(run.stat("max_health"))
	marker.color = SWING_COLOR
	marker.visible = false
	run.cooking.eaten.connect(_on_eaten)
	_on_eaten()
	run.loadout_changed.connect(_on_loadout_changed)
	_on_loadout_changed()


func _on_loadout_changed() -> void:
	_charge_left = 0.0
	sprite.texture = Data.chef_art(run.chef)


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
	_secondary_wait = maxf(_secondary_wait - delta, 0.0)
	_secondary_shown = maxf(_secondary_shown - delta, 0.0)
	_swing_shown = maxf(_swing_shown - delta, 0.0)
	dodge_wait = maxf(dodge_wait - delta, 0.0)
	_safe_left = maxf(_safe_left - delta, 0.0)
	_hurt_safe = maxf(_hurt_safe - delta, 0.0)

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_aim()
	facing = aim_direction
	if _pressed.has("dodge") and dodge_wait <= 0.0:
		_dodge(direction.normalized() if direction != Vector2.ZERO else aim_direction)
	velocity = direction * Data.pixels(run.stat("move_speed"))
	if _charge_left > 0.0:
		velocity = _charge_velocity
	if _dash_left > 0.0:
		velocity = _dash_velocity
	# Dashes and charges go through enemies.
	var through := _dash_left > 0.0 or _charge_left > 0.0 or not _enemies_inside().is_empty()
	collision_mask = WORLD_LAYER if through else WORLD_LAYER | ENEMY_LAYER
	move_and_slide()
	if _dash_left > 0.0:
		_touch_enemies()
		_dash_left -= delta
		if _dash_left <= 0.0001:
			_dash_left = 0.0
	if _charge_left > 0.0:
		_charge_into_enemies()
		_charge_left -= delta
		if _charge_left <= 0.0001:
			_charge_left = 0.0

	if _wants("attack") and _reload <= 0.0:
		_reload = run.weapon(PRIMARY).interval
		_pressed.erase("attack")
		_use(PRIMARY)
	if _wants("secondary") and _secondary_wait <= 0.0 and not is_instance_valid(_lid):
		_secondary_wait = run.weapon(SECONDARY).interval
		_secondary_shown = SECONDARY_SHOWN
		_pressed.erase("secondary")
		_use(SECONDARY)
	if _pressed.erase("potion"):
		_drink()
	for action: String in _pressed.keys():
		_pressed[action] -= delta
		if _pressed[action] <= 0.0:
			_pressed.erase(action)
	marker.visible = _swing_shown > 0.0
	_show_weapon()
	if _safe_left > 0.0:
		sprite.modulate = SAFE_COLOR
	elif _hurt_safe > 0.0 and fmod(_hurt_safe, BLINK_SECONDS * 2.0) < BLINK_SECONDS:
		sprite.modulate.a = 0.35


func _wants(action: String) -> bool:
	if not Input.is_action_pressed(action):
		_held.erase(action)
	return _pressed.has(action) or _held.has(action)


## Where the mouse points in the room, as if the screen weren't shaking.
func _mouse() -> Vector2:
	return get_global_mouse_position() - get_viewport().get_camera_2d().offset


func _aim() -> void:
	var to_mouse := _mouse() - global_position - CHEST
	if to_mouse.length() > 1.0:
		aim_direction = to_mouse.normalized()


## The primary, or for a moment after using it the secondary, pointing at the mouse.
func _show_weapon() -> void:
	var dish := SECONDARY if _secondary_shown > 0.0 or _charge_left > 0.0 else PRIMARY
	held.texture = Data.weapon_art(run.weapon_id(dish))
	held.offset.x = held.texture.get_width() / 2.0 + 9.0
	held.visible = dish == PRIMARY or run.weapon(dish).kind in ["swing", "charge"]
	held.rotation = aim_direction.angle()
	held.show_behind_parent = aim_direction.y < -0.4
	if _swing_shown > 0.0 and run.weapon(dish).kind == "swing":
		held.rotation += lerpf(SWING_ARC, -SWING_ARC, _swing_shown / SWING_SHOWN)


func _use(dish: String) -> void:
	var weapon := run.weapon(dish)
	Feel.sound(weapon.sound)
	match weapon.kind:
		"shot":
			_shoot(dish, weapon)
		"swing":
			_swing(dish, weapon)
		"charge":
			_charge(weapon)
		"boomerang":
			_throw_lid(dish, weapon)
		"bomb":
			_throw_bomb(dish, weapon)


func _attack_hit(dish: String) -> Hit:
	var hit := Hit.new(run.weapon_damage(dish), run.attack_effects(dish), run.cooking.lasting(dish))
	hit.weight = run.weapon(dish).weight
	if randf() * 100.0 < run.stat("crit_chance"):
		hit.damage *= _stats.crit_multiplier
		hit.crit = true
	return hit


func _pushing_hit(dish: String, weapon: Dictionary, direction: Vector2) -> Hit:
	var hit := _attack_hit(dish)
	hit.push = direction * Data.pixels(weapon.push)
	return hit


func _shoot(dish: String, weapon: Dictionary) -> void:
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(self, aim_direction, _pushing_hit(dish, weapon, aim_direction), weapon.speed, weapon.range, ENEMY_LAYER)
	if weapon.has("art"):
		shot.texture = Data.weapon_art(weapon.art)
	shot.position = position
	get_parent().add_child(shot)


func _swing(dish: String, weapon: Dictionary) -> void:
	_swing_shown = SWING_SHOWN
	var centre := global_position + aim_direction * Data.pixels(weapon.forward)
	marker.radius = Data.pixels(weapon.radius)
	marker.global_position = centre
	for enemy in _fighters_in(centre, Data.pixels(weapon.radius), ENEMY_LAYER):
		_push_hit(dish, weapon, enemy, aim_direction)


func _push_hit(dish: String, weapon: Dictionary, enemy: Node2D, direction: Vector2, from: Vector2 = global_position) -> void:
	var hit := _pushing_hit(dish, weapon, direction)
	hit.from = from
	deal(hit, enemy)


## Runs forward and hits everyone on the way once. Unlike a dash, it isn't safe.
func _charge(weapon: Dictionary) -> void:
	_charge_left = weapon.seconds
	_charge_velocity = aim_direction * Data.pixels(weapon.distance) / _charge_left
	_charge_touched.clear()


func _charge_into_enemies() -> void:
	var weapon := run.weapon(SECONDARY)
	for enemy in _fighters_in(global_position, Data.pixels(weapon.radius), ENEMY_LAYER):
		if enemy not in _charge_touched:
			_charge_touched.append(enemy)
			_push_hit(SECONDARY, weapon, enemy, _charge_velocity.normalized())


func _throw_lid(dish: String, weapon: Dictionary) -> void:
	_lid = LID_SCENE.instantiate()
	# Away from you both ways, so it never drags anyone closer.
	var make_hit := func(victim: Node2D) -> Hit: return _pushing_hit(dish, weapon, global_position.direction_to(victim.global_position))
	_lid.setup(self, aim_direction, make_hit, weapon.speed, weapon.range)
	_lid.position = position
	get_parent().add_child(_lid)


func _throw_bomb(dish: String, weapon: Dictionary) -> void:
	var bomb: Bomb = BOMB_SCENE.instantiate()
	var target := global_position + (_mouse() - global_position).limit_length(Data.pixels(weapon.range))
	var edge := FLOOR_HALF * Data.TILE_PIXELS
	bomb.position = target.clamp(room_centre - edge, room_centre + edge)
	var radius := Data.pixels(weapon.radius)
	bomb.setup(position + CHEST, weapon.seconds, radius, func(centre: Vector2) -> void:
		Feel.sound("explode")
		for enemy in _fighters_seen_from(centre, centre, radius, ENEMY_LAYER):
			_push_hit(dish, weapon, enemy, centre.direction_to(enemy.global_position), Vector2.INF))  # from above
	get_parent().add_child(bomb)


## A dash that nothing can hit at first and that goes through enemies.
func _dodge(direction: Vector2) -> void:
	_pressed.erase("dodge")
	dodge_wait = maxf(run.stat("dodge_cooldown"), _stats.dodge_min_cooldown)
	_safe_left = run.stat("dodge_safety")
	_dash_left = _stats.dodge_seconds
	_dash_velocity = direction * Data.pixels(run.stat("dodge_distance")) / _dash_left
	_dash_touched.clear()
	_charge_left = 0.0
	vitals.heal(run.stat("dodge_heal"))
	Feel.sound("dash")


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
	if _safe_left > 0.0 or _hurt_safe > 0.0:
		return 0.0
	if hit.damage > 0.0:
		_hurt_safe = _stats.hurt_safe_seconds
		if blocks > 0:
			blocks -= 1
			Feel.sound("block")
			return 0.0
	return super(hit)


func _react(_hit: Hit, damage: float) -> void:
	Feel.hurt(self, damage)


func debug_text() -> String:
	var text := _debug_lines(run.stat("move_speed"),
			"%d / %d" % [roundi(run.weapon_damage(PRIMARY)), roundi(run.weapon_damage(SECONDARY))], [] as Array[String])
	var primary := run.attack_effects(PRIMARY)
	var secondary := run.attack_effects(SECONDARY)
	if not primary.is_empty():
		text += "\n%s: %s" % [run.weapon(PRIMARY).name, _effect_names(primary)]
	if not secondary.is_empty():
		text += "\n%s: %s" % [run.weapon(SECONDARY).name, _effect_names(secondary)]
	return text
