extends "res://scripts/game/fighter.gd"
## WASD moves, the mouse aims, and neither affects the other. With a controller, the right stick
## aims, and a little help finishes the job. Only if you leave it alone and don't attack, you look
## where you walk.
## Each action reads its numbers from the run, and its effects from its own dish. attacks.gd does
## what the weapons do. Charges are here, because they move the player.

const RunState := preload("res://scripts/core/run_state.gd")
const Attacks := preload("res://scripts/game/attacks.gd")
const Ghost := preload("res://scripts/game/ghost.gd")
const Second := preload("res://scripts/game/second.gd")
const Pad := preload("res://scripts/game/pad.gd")
const Overhead := preload("res://scripts/game/overhead.gd")
const DASH_RING := 17.0
const DASH_WAITING := Color(0.0, 0.0, 0.0, 0.35)
const DASH_COLOR := Color(0.75, 0.95, 1.0, 0.85)
const READY_SECONDS := 0.25
const BUBBLE := Color(0.6, 0.85, 1.0, 0.55)
const PRIMARY := "main_dish"
const SECONDARY := "appetizer"
const BLINK_SECONDS := 0.06
const SWING_ARC := 1.2  # radians to each side
const SECONDARY_SHOWN := 0.25
const HAND := Vector2(0, -17)  # only where the weapon is drawn, not where shots start
const FLING_SECONDS := 0.18
const BUBBLE_MIDDLE := Vector2(0, -20)
const BACKWARDS := -0.35  # aiming this much away from where you go
const CHEST := Attacks.CHEST
const SWING_SHOWN := 0.12
const SAFE_COLOR := Color(0.6, 1.6, 2.0, 0.7)
const SAVED_SECONDS := 1.5  # nothing can hurt you after a second wind
const BUFFER_SECONDS := 0.2
const HELD_COLOR := Color(1.0, 0.75, 0.35)
const RUSH_COLOR := Color(1.25, 1.1, 1.3)
const TOAST := Color(1.0, 0.6, 0.2)  # the attacks a Hot Toddy has left
const SHELL := Color(1.0, 0.72, 0.3)
const TILT := 0.35  # of the right stick, less is nothing
const SIGHT := 58.0  # where the mark is that shows where you aim
const SIGHT_COLOR := Color(1.0, 0.95, 0.7, 0.8)
const CHARGED := Color(1.7, 1.4, 0.8)  # the weapon, when the next hit does more
const BEAT_RING := 26.0
const BEAT := Color(1.0, 0.85, 0.4, 0.95)
const BREW := Color(1.0, 0.5, 0.25, 0.95)
const BEAT_WAITING := Color(1.0, 1.0, 1.0, 0.3)
const BEAT_BACK := Color(0.0, 0.0, 0.0, 0.6)
const FIRM := Color(1.0, 0.85, 0.4, 0.75)
const LEAP_HEIGHT := 26.0
const LEAF := Color(0.45, 0.8, 0.3)
const LEAF_BACK := Color(0.1, 0.2, 0.08)
const TASTY := Color(0.95, 0.4, 0.25, 0.95)
const NUTTY := Color(1.0, 0.7, 0.3, 0.95)
const COCOA := Color(0.5, 0.27, 0.16)
const JAM := Color(0.93, 0.16, 0.25)
const GRIP := 3.5  # how fast you get going or stop on something slippery
const AGAIN_SECONDS := 0.14  # between an attack and the same one again
const BUFFERED := ["attack", "secondary", "dodge", "potion"]

var run: RunState
var aim_direction := Vector2.UP
var room: Node2D  # the one you are in
var _hops := false  # dashing off high ground
var dodge_wait := 0.0
var _ready_shown := 0.0  # just after the dash is back
var room_centre := Vector2.ZERO
var blocks := 0  # hits that will do nothing, renewed in every room
var _pressed: Dictionary[String, float] = {}  # recent presses, so one made slightly early still counts
var _held: Dictionary[String, bool] = {}  # only presses made during play, not on the station
var _reload := 0.0
var _secondary_wait := 0.0
var _swing_shown := 0.0
var _secondary_shown := 0.0  # it's in hand for a moment after using it
var _pulled := Vector2.ZERO
var _flung := Vector2.ZERO
var _glide := Vector2.ZERO  # how you were going, without anything that drags you
var _flung_left := 0.0
var _held_left := 0.0  # something holds on to you
var _hold_safe := 0.0  # before anything can again
var rush_left := 0.0  # seconds of being faster, from sugar
var _rush_speed := 1.0
var _hurry_left := 0.0  # seconds of attacking faster, in a hot pan
var _hurry_speed := 1.0
var _strides := false  # fast since a dash, until you attack, from Trail Mix
var _twice := 0  # attacks that happen twice, from Hot Toddy
var shell_left := 0.0  # seconds that sugar is around you, from Crème Brûlée
var _shell_wait := 0.0  # until there can be sugar again after it broke
var _dodge_full := 1.0  # how long the wait after this dash was
var _charge_power := 1.0
var _charge_plain := false
var _charge_left := 0.0
var _charge_velocity := Vector2.ZERO
var _charge_touched: Array[Node2D] = []
var _lid: Node2D  # can't throw another until this one is back
var _dash_left := 0.0
var _dash_velocity := Vector2.ZERO
var _dash_touched: Array[Node2D] = []
var _dash_shots := 0  # still to fire during this dash
var _safe_left := 0.0
var _hurt_safe := 0.0  # after getting hurt, so a group can't hit you all at once
var _stats: Dictionary = Data.balance.player
var _breath := 0.0  # how far the animations are, from 0 to 1
var _stride := 0.0
var _dash_shown := 0.0
var _dash_way := Vector2.RIGHT
var _hurt_shown := 0.0
var _blade: Node2D  # the primary is out there, and there is no other
var _fill := -1.0  # how far a weapon you hold is wound up, 0 to 1, or -1
var _leap_left := 0.0
var _leap_seconds := 1.0
var _leap_velocity := Vector2.ZERO
var _leap := {}  # what happens when it lands
var _slowed := 0.0  # seconds left of walking slower, from a Heavy handle
var _leads := 0.0  # seconds in which an attack is the first after a dash
var slices := 0  # of tart, that a guardian put on you
var _dash_length := 0.2  # seconds
var _dash_height := 0.0  # of a Meringue
var _slick_left := 0.0  # seconds of sliding around
var _tired_left := 0.0  # seconds of walking slower, from cold tea
var _tired := 1.0
var _slip := 0.0  # evasion, counted up. At 1 a hit misses.

var _pad_aim := Vector2.UP  # without the help
var _pad_goal := Vector2.ZERO  # what a mouse would point at

var attacks := Attacks.new()

@onready var held: Sprite2D = $Weapon


## Call before adding the player to the tree.
func setup(state: RunState) -> void:
	run = state


func _ready() -> void:
	_start(run.stat("max_health"))
	attacks.setup(self, run)
	add_child(attacks)
	run.cooking.eaten.connect(_on_eaten)
	_on_eaten()
	run.cooking.improved.connect(_apply_meal)
	vitals.saved.connect(_on_saved)
	run.loadout_changed.connect(_on_loadout_changed)
	_on_loadout_changed()
	var overhead := Overhead.new()
	overhead.only_effects = true
	add_child(overhead)


## Something drags the player along for this frame. Dashes are stronger.
func pull(way: Vector2) -> void:
	_pulled = way


## Throws the player this far, unless a dash is keeping them safe. Hits alone never move them.
## Returns whether it worked.
func fling(way: Vector2) -> bool:
	if _safe_left > 0.0 or vitals.is_dead() or run.rooted > 1.0:
		return false
	_flung = way / FLING_SECONDS
	_flung_left = FLING_SECONDS
	return true


## Can't walk for a while, unless a dash or a charge gets you free. Returns whether it worked.
func hold(seconds: float) -> bool:
	if _safe_left > 0.0 or _hurt_safe > 0.0 or _hold_safe > 0.0 or _dash_left > 0.0 or vitals.is_dead():
		return false
	_held_left = seconds
	_hold_safe = seconds + _stats.hold_safe_seconds
	return true


func rush(seconds: float, speed: float) -> void:
	rush_left = maxf(rush_left, seconds)
	_rush_speed = speed


func hurry(seconds: float, speed: float) -> void:
	_hurry_left = seconds
	_hurry_speed = speed


func is_hurried() -> bool:
	return _hurry_left > 0.0


## How much faster than normal you walk.
func _haste() -> float:
	var faster := _rush_speed if rush_left > 0.0 else 1.0
	return maxf(faster, run.cooking.recipe("trail_mix").speed) if _strides else faster


func is_filling() -> bool:
	return _fill >= 0.0


## Something slippery is under your feet.
func slip() -> void:
	_slick_left = 0.15


## Walks slower for a while.
func tire(seconds: float, share: float) -> void:
	_tired_left = seconds
	_tired = share


func let_go() -> void:
	_held_left = 0.0


func is_held() -> bool:
	return _held_left > 0.0


func _on_rim() -> bool:
	return room.is_rim(global_position) or room.is_rim(global_position + Vector2(0, -12))


func _on_loadout_changed() -> void:
	_charge_left = 0.0
	_leap_left = 0.0
	_fill = -1.0
	dress(sprite, run.chef)


func _apply_meal() -> void:
	vitals.set_max_health(run.stat("max_health"))
	_apply_defenses()
	_ready_last_chance()


## What the meal protects from, less what this dungeon takes away.
func _apply_defenses() -> void:
	for kind: String in Data.elements.kinds:
		vitals.resists[kind] = run.defense(kind)
	vitals.healing = 1.0 - run.dungeon.get("heal", 0.0) / 100.0


## Without a kind of its own, a hit is what the biome makes of it. Some Spores add more on top.
func _shares(hit: Hit) -> Dictionary:
	var shares := {}
	var here: String = room.element() if room != null else ""
	if hit.kind != "":
		shares[hit.kind] = 1.0
	elif here != "":
		shares = {"blunt": 1.0 - Data.elements.biome_share, here: Data.elements.biome_share}
	else:
		shares.blunt = 1.0
	var more: Dictionary = run.dungeon.get("kinds", {})
	for kind: String in more:
		shares[kind] = shares.get(kind, 0.0) + more[kind] / 100.0
	return shares


## However hard the dungeon is, one hit never kills you from full health.
func _most_at_once() -> float:
	return vitals.max_health * Data.elements.most_at_once


## Counts up instead of rolling dice, so 25% means every fourth hit. Returns whether this one misses.
func _evades() -> bool:
	_slip += run.evasion() / 100.0
	if _slip < 0.9999:
		return false
	_slip -= 1.0
	return true


## The next hit will miss.
func is_slippery() -> bool:
	return run.evasion() > 0.0 and _slip + run.evasion() / 100.0 >= 0.9999


## In dungeons grown from a Spore, the elements do more than hurt. Resistance makes that shorter.
func _suffer(hit: Hit, shares: Dictionary) -> void:
	if hit.lingers or run.dungeon.get("level", 0) == 0:
		return
	for kind: String in shares:
		if shares[kind] < Data.elements.works_from_share:
			continue
		var lasting := 1.0 - clampf(vitals.resists.get(kind, 0.0), -100.0, 100.0) / 100.0
		var effect: String = Data.elements.kinds[kind].get("effect", "")
		if effect != "":
			vitals.apply_effect(effect, lasting)
		elif kind == "lightning" and room != null:
			room.strike(global_position, hit.damage * Data.elements.bolt.damage)


func _on_eaten() -> void:
	_apply_meal()
	vitals.shield = 0.0
	shell_left = 0.0
	_shell_wait = 0.0
	_strides = false
	_twice = 0
	start_room()


func _ready_last_chance() -> void:
	vitals.last_chance = 0.0 if run.second_wind_used else run.stat("second_wind")


func _on_saved() -> void:
	run.second_wind_used = true
	_hurt_safe = SAVED_SECONDS
	Feel.sound("block", 0.6)


## Finishes off whoever is weak enough, but only with a hit that hurt.
func deal(hit: Hit, victim: Node2D) -> void:
	if attacks.specials.keep_for_later(hit, victim):
		return
	var before: float = victim.vitals.health
	super(hit, victim)
	var line: float = run.stat("finish") / 100.0
	if line > 0.0 and victim.vitals.health < before and victim.has_method("finish"):
		victim.finish(line)


func start_room() -> void:
	_apply_defenses()
	_ready_last_chance()
	blocks = int(run.stat("room_block"))
	_fill = -1.0
	_leap_left = 0.0
	slices = 0
	_slick_left = 0.0
	_tired_left = 0.0
	attacks.specials.start()
	let_go()


func _unhandled_input(event: InputEvent) -> void:
	for action: String in BUFFERED:
		# A trigger says that it's pressed at every little change.
		if event.is_action_pressed(action) and not (event is InputEventJoypadMotion and _held.has(action)):
			_pressed[action] = BUFFER_SECONDS
			_held[action] = true


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	run.tick(delta)
	_hurry_left = maxf(_hurry_left - delta, 0.0)
	var pace := delta * (_hurry_speed if is_hurried() else 1.0) * attacks.passives.pace()
	_reload = maxf(_reload - pace, 0.0)
	_secondary_wait = maxf(_secondary_wait - pace, 0.0)
	shell_left = maxf(shell_left - delta, 0.0)
	_shell_wait = maxf(_shell_wait - delta, 0.0)
	_strides = _strides and run.cooking.has_mix("side", "trail_mix")
	_secondary_shown = maxf(_secondary_shown - delta, 0.0)
	_swing_shown = maxf(_swing_shown - delta, 0.0)
	_ready_shown = maxf(_ready_shown - delta, 0.0)
	if dodge_wait > 0.0 and dodge_wait <= delta:
		_ready_shown = READY_SECONDS
	dodge_wait = maxf(dodge_wait - delta, 0.0)
	queue_redraw()
	_safe_left = maxf(_safe_left - delta, 0.0)
	_hurt_safe = maxf(_hurt_safe - delta, 0.0)
	_hold_safe = maxf(_hold_safe - delta, 0.0)
	_held_left = maxf(_held_left - delta, 0.0)
	_slowed = maxf(_slowed - delta, 0.0)
	_leads = maxf(_leads - delta, 0.0)
	_slick_left = maxf(_slick_left - delta, 0.0)
	_tired_left = maxf(_tired_left - delta, 0.0)

	rush_left = maxf(rush_left - delta, 0.0)
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_aim()
	facing = aim_direction
	if _pressed.has("dodge") and dodge_wait <= 0.0 and _dash_left <= 0.0:
		_dodge(direction.normalized() if direction != Vector2.ZERO else aim_direction)
	velocity = direction * Data.pixels(run.stat("move_speed")) * _haste() * (1.0 - vitals.stacks("frosted") * Data.balance.effects.frosted.slow) * (run.handle().get("slow", 1.0) if _slowed > 0.0 or is_filling() else 1.0) * (_tired if _tired_left > 0.0 else 1.0)
	if _slick_left > 0.0:
		velocity = _glide.lerp(velocity, minf(GRIP * delta, 1.0))
	_glide = velocity
	velocity += _pulled if run.rooted == 1.0 else Vector2.ZERO
	_pulled = Vector2.ZERO
	if is_held():
		velocity = Vector2.ZERO
	if _flung_left > 0.0:
		_flung_left -= delta
		velocity = _flung
	if _charge_left > 0.0:
		velocity = _charge_velocity
	if _leap_left > 0.0:
		velocity = _leap_velocity
	if _dash_left > 0.0:
		velocity = _dash_velocity
	# Dashes and charges go through enemies.
	var through := _dash_left > 0.0 or _charge_left > 0.0 or _leap_left > 0.0 or not _enemies_inside().is_empty()
	collision_mask = WORLD_LAYER if through else WORLD_LAYER | ENEMY_LAYER
	if not _hops:
		collision_mask |= LEDGE_LAYER
	var before := global_position
	move_and_slide()
	attacks.flavors.walked(global_position - before)
	attacks.passives.tick(delta, global_position - before)
	attacks.specials.tick(delta, global_position - before)
	if _dash_left > 0.0:
		_touch_enemies()
		attacks.passives.dashing()
		_fire_while_dashing()
		_dash_left -= delta
		if _dash_left <= 0.0001:
			_dash_left = 0.0
			if _hops and _on_rim():  # all the way down
				_dash_left = delta
				_dash_velocity = global_position.direction_to(room.landing(global_position)) * _dash_velocity.length()
			else:
				_hops = false
				attacks.passives.dash_ended()
				attacks.specials.dash_ended()
	if _charge_left > 0.0:
		_charge_into_enemies()
		_charge_left -= delta
		if _charge_left <= 0.0001:
			_charge_left = 0.0

	if _leap_left > 0.0:
		_leap_left -= delta
		if _leap_left <= 0.0001:
			_leap_left = 0.0
			_land()
	if run.weapon(PRIMARY).has("hold"):
		_wind_up(pace)
	elif _wants("attack") and _reload <= 0.0 and not is_instance_valid(_blade):
		_pressed.erase("attack")
		_attack(PRIMARY)
	if _wants("secondary") and _secondary_wait <= 0.0 and not is_instance_valid(_lid):
		_secondary_shown = SECONDARY_SHOWN
		_pressed.erase("secondary")
		_attack(SECONDARY)
	if _pressed.erase("potion"):
		_drink()
	for action: String in _pressed.keys():
		_pressed[action] -= delta
		if _pressed[action] <= 0.0:
			_pressed.erase(action)
	_show_weapon()
	_animate(delta)
	if _safe_left > 0.0:
		sprite.modulate = SAFE_COLOR
	elif is_held():
		sprite.modulate = HELD_COLOR
	elif _haste() > 1.0 and _flash <= 0.0:
		sprite.modulate = RUSH_COLOR
	elif _hurt_safe > 0.0 and fmod(_hurt_safe, BLINK_SECONDS * 2.0) < BLINK_SECONDS:
		sprite.modulate.a = 0.35


## The body looks where you aim, and the legs run backwards if you go the other way. Only a dash
## turns it.
func _animate(delta: float) -> void:
	var moves: Dictionary = Data.moves.get(run.chef, {})
	if moves.is_empty():
		return
	sprite.position.y = -LEAP_HEIGHT * sin(PI * _leap_left / _leap_seconds) if _leap_left > 0.0 else 0.0
	if _dash_left > 0.0 and _dash_height > 0.0:
		sprite.position.y -= _dash_height * sin(PI * clampf(_dash_left / _dash_length, 0.0, 1.0))
	_dash_shown = maxf(_dash_shown - delta, 0.0)
	_hurt_shown = maxf(_hurt_shown - delta, 0.0)
	_breath = fmod(_breath + delta / moves.idle.seconds, 1.0)
	var on_the_way := velocity.length() * delta / float(moves.run.pixels)
	_stride = fposmod(_stride + (-on_the_way if velocity.normalized().dot(aim_direction) < BACKWARDS else on_the_way), 1.0)
	if _dash_shown > 0.0:
		sprite.frame = move_frame(run.chef, "dash", 1.0 - _dash_shown / moves.dash.seconds, _dash_way)
	elif _hurt_shown > 0.0:
		sprite.frame = move_frame(run.chef, "hurt", 1.0 - _hurt_shown / moves.hurt.seconds, aim_direction)
	elif on_the_way > 0.0:
		sprite.frame = move_frame(run.chef, "run", _stride, aim_direction)
	else:
		sprite.frame = move_frame(run.chef, "idle", _breath, aim_direction)


## How much longer until the secondary works again, from 1 to 0.
func secondary_wait() -> float:
	return 1.0 if is_instance_valid(_lid) else clampf(_secondary_wait / run.weapon(SECONDARY).interval, 0.0, 1.0)


## A ring at your feet fills up until you can dash again, and a bubble is around you while the next
## hit is blocked.
func _draw() -> void:
	if vitals == null or vitals.is_dead():
		return
	if is_slippery():
		for i in 3:
			var turn := Time.get_ticks_msec() / 500.0 + TAU * i / 3.0
			draw_arc(BUBBLE_MIDDLE, 27.0, turn, turn + 1.1, 10, Color(0.8, 1.0, 0.9, 0.55), 2.0)
	draw_set_transform(Vector2(0, 9), 0.0, Vector2(1.0, 0.55))
	if dodge_wait > 0.0:
		var share := 1.0 - dodge_wait / _dodge_full
		draw_arc(Vector2.ZERO, DASH_RING, 0.0, TAU, 32, DASH_WAITING, 3.0)
		draw_arc(Vector2.ZERO, DASH_RING, -PI / 2.0, -PI / 2.0 + TAU * clampf(share, 0.0, 1.0), 32, DASH_COLOR, 3.0)
	elif _ready_shown > 0.0:
		var left := _ready_shown / READY_SECONDS
		draw_arc(Vector2.ZERO, DASH_RING + 7.0 * (1.0 - left), 0.0, TAU, 32, Color(DASH_COLOR, DASH_COLOR.a * left), 3.0)
	_draw_beats(attacks.passives.beats(), BEAT_RING, BEAT)
	_draw_beats(attacks.passives.brew(), BEAT_RING + 9.0, BREW)
	_draw_beats(attacks.specials.hits(), BEAT_RING + 18.0, TASTY)
	_draw_beats(attacks.specials.steps(), BEAT_RING + 27.0, NUTTY)
	draw_set_transform(Vector2.ZERO)
	_draw_extras()
	if attacks.passives.is_firm():
		for i in 6:
			draw_arc(BUBBLE_MIDDLE, 38.0, TAU * i / 6.0 + 0.12, TAU * (i + 1) / 6.0 - 0.12, 6, FIRM, 3.0)
	if Pad.used:  # there is no mouse to look at
		draw_set_transform(CHEST + aim_direction * SIGHT, aim_direction.angle())
		draw_polyline([Vector2(-5, -6), Vector2(2, 0), Vector2(-5, 6)], Color(0, 0, 0, 0.6), 5.0)
		draw_polyline([Vector2(-5, -6), Vector2(2, 0), Vector2(-5, 6)], SIGHT_COLOR, 2.0)
		draw_set_transform(Vector2.ZERO)
	var twice := _twice + attacks.passives.swings
	for i in twice:
		var spot := Vector2((i - (twice - 1) / 2.0) * 9.0, 25.0 + sin(Time.get_ticks_msec() / 150.0 + i))
		draw_colored_polygon([spot + Vector2(0, -5), spot + Vector2(4, 0), spot + Vector2(0, 5), spot + Vector2(-4, 0)], Color(0.2, 0.06, 0.02, 0.8))
		draw_colored_polygon([spot + Vector2(0, -3), spot + Vector2(2.5, 0), spot + Vector2(0, 3), spot + Vector2(-2.5, 0)], TOAST)
	if shell_left > 0.0:
		_draw_shell()
	for i in blocks:
		draw_arc(BUBBLE_MIDDLE, 34.0 + i * 4.0, 0.0, TAU, 32, BUBBLE, 2.0)


## Leaves while you're planted, a cup while there's more in it, and slices that aren't yours.
func _draw_extras() -> void:
	if run.rooted > 1.0:
		for i in 6:
			var way := Vector2.from_angle(TAU * i / 6.0 + 0.3) * Vector2(1.0, 0.5)
			var foot := Vector2(0, 10) + way * 9.0
			var tip := Vector2(0, 10) + way * 27.0 + Vector2(0, -4)
			var side := way.orthogonal().normalized() * 5.0
			draw_colored_polygon([foot, foot.lerp(tip, 0.5) + side * 1.4, tip + way * 3.0, foot.lerp(tip, 0.5) - side * 1.4], LEAF_BACK)
			draw_colored_polygon([foot, foot.lerp(tip, 0.5) + side, tip, foot.lerp(tip, 0.5) - side], LEAF)
	if attacks.specials.has_second_cup():
		var cup := Vector2(25, -52)
		draw_rect(Rect2(cup + Vector2(-7, -6), Vector2(17, 14)), Color(0.12, 0.06, 0.05))
		draw_rect(Rect2(cup + Vector2(-5, -4), Vector2(11, 10)), Color(1.0, 0.96, 0.9))
		draw_rect(Rect2(cup + Vector2(-4, -4), Vector2(9, 3)), COCOA)
	for i in slices:
		var spot := Vector2((i - (slices - 1) / 2.0) * 14.0, -70)
		draw_colored_polygon([spot + Vector2(-8, -7), spot + Vector2(8, -7), spot + Vector2(0, 9)], Color(0.2, 0.05, 0.05))
		draw_colored_polygon([spot + Vector2(-5, -5), spot + Vector2(5, -5), spot + Vector2(0, 6)], JAM)


## A mark for each attack until something happens. The last one glows once it's next.
func _draw_beats(beats: Array[int], radius: float, color: Color) -> void:
	if beats.is_empty():
		return
	var step := PI / beats[1]
	for i in beats[1]:
		var from := PI - step * i - 0.06
		var is_next: bool = i == beats[1] - 1 and beats[0] == i
		draw_arc(Vector2.ZERO, radius, from + 0.03, from - step + 0.09, 8, BEAT_BACK, 7.0)
		draw_arc(Vector2.ZERO, radius, from, from - step + 0.12, 8, color if i < beats[0] else Color(color, 0.45 + 0.35 * sin(Time.get_ticks_msec() / 90.0)) if is_next else BEAT_WAITING, 4.0)


## Facets of burnt sugar. They flicker just before they're gone.
func _draw_shell() -> void:
	var seen := 1.0 if shell_left > 0.7 or fmod(shell_left, 0.2) > 0.1 else 0.35
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 8.0 + PI / 8.0)
		outer.append(BUBBLE_MIDDLE + way * Vector2(31, 41))
		inner.append(BUBBLE_MIDDLE + way * Vector2(22, 30))
	draw_colored_polygon(outer.slice(0, 8), Color(SHELL, 0.3 * seen))
	for i in 8:
		draw_line(outer[i], inner[i], Color(SHELL, 0.55 * seen), 1.5)
	draw_polyline(inner, Color(SHELL, 0.4 * seen), 1.5)
	draw_polyline(outer, Color(SHELL.darkened(0.45), seen), 5.0)
	draw_polyline(outer, Color(SHELL.lightened(0.35), seen), 2.0)


func _wants(action: String) -> bool:
	if not Input.is_action_pressed(action):
		_held.erase(action)
	return _pressed.has(action) or _held.has(action)


## Where you point in the room, as if the screen weren't shaking.
func _goal() -> Vector2:
	if Pad.used:
		return _pad_goal
	return get_global_mouse_position() - get_viewport().get_camera_2d().offset


func _aim_with_pad() -> void:
	var tilt := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	var walk := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if tilt.length() > TILT:
		_pad_aim = tilt.normalized()
	elif walk.length() > TILT and not Input.is_action_pressed("attack") and not Input.is_action_pressed("secondary"):
		_pad_aim = walk.normalized()
	aim_direction = _pad_aim
	var from := global_position + CHEST
	_pad_goal = from + _pad_aim * Data.pixels(_stats.pad_reach)
	var closest := deg_to_rad(_stats.pad_help_degrees)
	for enemy in attacks.by_distance(global_position, [] as Array[int], Data.pixels(_stats.pad_help_reach)):
		var off := absf(_pad_aim.angle_to(global_position.direction_to(enemy.global_position)))
		if off < closest:
			closest = off
			_pad_goal = enemy.global_position + CHEST
			aim_direction = from.direction_to(_pad_goal)


func _aim() -> void:
	if Pad.used:
		_aim_with_pad()
		return
	var to_mouse := _goal() - global_position - CHEST
	if to_mouse.length() > 1.0:
		aim_direction = to_mouse.normalized()


## The primary, or for a moment after using it the secondary, pointing at the mouse.
func _show_weapon() -> void:
	var dish := SECONDARY if _secondary_shown > 0.0 or _charge_left > 0.0 else PRIMARY
	held.texture = Data.weapon_art(run.weapon_id(dish))
	held.offset.x = held.texture.get_width() / 2.0 + 9.0
	held.visible = (dish == PRIMARY and not is_instance_valid(_blade)) or run.weapon(dish).kind in ["swing", "charge"]
	held.position = HAND + Vector2(-Data.moves.hand_side[run.chef] * aim_direction.y, 0)  # the right hand
	held.modulate = CHARGED if attacks.passives.is_charged() or attacks.specials.soaked > 0.0 or _fill >= 1.0 else Color.WHITE
	held.scale = Vector2.ONE * (1.0 + 0.45 * maxf(_fill, 0.0) if dish == PRIMARY else 1.0)
	if dish == PRIMARY and run.fitted("temper") != Data.parts.start.temper:
		held.modulate *= Color.WHITE.lerp(Color(str(Data.elements.kinds[run.fitted("temper")].color)), 0.4) * 1.25
	held.rotation = aim_direction.angle()
	held.show_behind_parent = aim_direction.y < -0.4
	if _swing_shown > 0.0 and run.weapon(dish).kind in ["swing", "leap"]:
		held.rotation += lerpf(SWING_ARC, -SWING_ARC, _swing_shown / SWING_SHOWN)


## Those you hold: longer is stronger, and it goes when you let go. A tap is a weak one.
func _wind_up(pace: float) -> void:
	if not is_filling():
		if _reload > 0.0 or _leap_left > 0.0 or not _wants("attack"):
			return
		_pressed.erase("attack")
		_fill = 0.0
	var weapon := run.weapon(PRIMARY)
	if Input.is_action_pressed("attack"):
		var before := _fill
		_fill = minf(_fill + pace / weapon.hold, 1.0)
		if before < 1.0 and _fill >= 1.0:
			Feel.sound("block", 1.5)
			Feel.effect("spark", self, HAND + aim_direction * 24.0, Color(1.0, 0.85, 0.4), 0.0, 1.3)
		return
	var strength := lerpf(weapon.least, 1.0, _fill)
	var filled := _fill
	_fill = -1.0
	if weapon.kind == "leap":
		_jump(weapon, filled)
	_attack(PRIMARY, strength)


## Up and over enemies, to where you point. Not safe, but quick.
func _jump(weapon: Dictionary, filled: float) -> void:
	let_go()
	var reach := Data.pixels(weapon.distance) * lerpf(0.35, 1.0, filled)
	_leap_seconds = weapon.seconds
	_leap_left = _leap_seconds
	_leap_velocity = (_goal() - CHEST - global_position).limit_length(reach) / _leap_seconds
	_leap = {}


func _land() -> void:
	if not _leap.is_empty():
		attacks._sure = _leap.sure
		attacks.slam(PRIMARY, global_position, aim_direction, _leap.power, _leap.plain)
		attacks._sure = false


## One you asked for, unlike the shots of a dash.
func _attack(dish: String, strength: float = 1.0) -> void:
	_strides = false
	var plan := attacks.passives.attacking(dish, _dash_left > 0.0)
	var wait: float = run.weapon(dish).interval * plan.wait
	if dish == PRIMARY:
		_reload = wait
	else:
		_secondary_wait = wait
	attacks.sure_crit = dish == PRIMARY and _leads > 0.0 and run.handle().has("seconds")
	if dish == PRIMARY:
		_leads = 0.0
		_slowed = run.handle().get("slow_seconds", 0.0)
	plan.power *= strength
	attacks.leaping = _leap_left > 0.0 and dish == PRIMARY
	var plain := _use(dish, plan.power, strength, true)
	if attacks.leaping:
		_leap = {"power": plan.power, "plain": plain, "sure": attacks.sure_crit}
	attacks.sure_crit = false
	attacks.leaping = false
	if plan.behind > 0.0:
		attacks.use(dish, self, -aim_direction, global_position * 2.0 - _goal(), plan.power * plan.behind, plain)
	for i in plan.again.size():
		_repeat(dish, plan.power * plan.again[i], AGAIN_SECONDS * (i + 1), plain)
	if _twice > 0:
		_twice -= 1
		_repeat(dish, plan.power * run.cooking.recipe("hot_toddy").power, run.cooking.recipe("hot_toddy").delay, plain)


## The same attack once more a moment later, from where you are now.
func _repeat(dish: String, power: float, delay: float, plain: bool) -> void:
	var echo := Ghost.new()
	echo.is_echo = true
	echo.power = power
	echo.setup(attacks, self, delay + run.cooking.recipe("hot_toddy").seconds)
	echo.copy(dish, _goal(), delay, plain)
	get_parent().add_child(echo)


## Returns whether it went without its forms.
func _use(dish: String, power: float = 1.0, strength: float = 1.0, asked: bool = false) -> bool:
	var plain := attacks.passives.is_plain()
	var weapon := run.weapon(dish)
	if weapon.kind in ["swing", "leap"]:
		_swing_shown = SWING_SHOWN
	elif weapon.kind == "charge":
		_charge(weapon)
		_charge_power = power
		_charge_plain = plain
	var lid: Node2D = attacks.use(dish, self, aim_direction, _goal(), power, plain)
	if lid != null and dish == SECONDARY:
		_lid = lid
	elif lid != null and asked:
		_blade = lid
	for ghost: Node2D in get_tree().get_nodes_in_group(Ghost.GHOSTS) + get_tree().get_nodes_in_group(Second.SECONDS_OF_YOU):
		ghost.copy(dish, _goal(), Data.twists.forms.ghost.delay, plain, strength)
	return plain


## Runs forward and hits everyone on the way once. Unlike a dash, it isn't safe.
func _charge(weapon: Dictionary) -> void:
	let_go()
	_charge_left = weapon.seconds
	_charge_velocity = aim_direction * Data.pixels(weapon.distance) / _charge_left
	_charge_touched.clear()


func _charge_into_enemies() -> void:
	for enemy in _fighters_in(global_position, attacks.charge_radius(SECONDARY, _charge_plain), ENEMY_LAYER):
		if enemy not in _charge_touched:
			_charge_touched.append(enemy)
			attacks.charge_into(SECONDARY, enemy, global_position, _charge_velocity.normalized(), _charge_power, _charge_plain)


## A dash that nothing can hit at first and that goes through enemies.
func _dodge(direction: Vector2) -> void:
	_pressed.erase("dodge")
	let_go()
	dodge_wait = attacks.passives.dashed(maxf(run.stat("dodge_cooldown"), _stats.dodge_min_cooldown))
	_dodge_full = maxf(dodge_wait, 0.01)
	_safe_left = run.stat("dodge_safety")
	var longer: float = attacks.specials.dashed()
	_dash_length = _stats.dodge_seconds * longer
	_dash_left = _dash_length
	_dash_height = run.cooking.recipe("meringue").height if longer > 1.0 else 0.0
	_dash_velocity = direction * Data.pixels(run.stat("dodge_distance")) / _stats.dodge_seconds
	if longer > 1.0:  # nothing on the floor or in the air gets you up there
		_safe_left = maxf(_safe_left, _dash_length)
	slices = 0
	_dash_touched.clear()
	_dash_way = direction
	_leap_left = 0.0
	_leads = run.handle().get("seconds", 0.0)
	_dash_shown = Data.moves.get(run.chef, {}).get("dash", {}).get("seconds", 0.0)
	_hops = room != null and (longer > 1.0 or room.is_high(global_position))
	_charge_left = 0.0
	vitals.heal(run.stat("dodge_heal"))
	Feel.sound("dash")
	Feel.effect("dust", self, Vector2(0, 10))
	_dash_shots = int(run.twist("dessert", "dash_shot"))
	var ghost_seconds := run.twist("dessert", "ghost")
	if ghost_seconds > 0.0:
		_leave_ghost(ghost_seconds)
	attacks.flavors.dashed(direction)
	_strides = run.cooking.has_mix("side", "trail_mix")
	if run.cooking.has_mix("dessert", "creme_brulee") and _shell_wait <= 0.0:
		shell_left = run.cooking.recipe("creme_brulee").seconds


## The oldest one goes if there are too many.
func _leave_ghost(seconds: float) -> void:
	var ghosts := get_tree().get_nodes_in_group(Ghost.GHOSTS)
	if ghosts.size() >= int(Data.twists.forms.ghost.most):
		ghosts[0].queue_free()
	var ghost := Ghost.new()
	ghost.setup(attacks, self, seconds)
	get_parent().add_child(ghost)


## Spread evenly over the dash.
func _fire_while_dashing() -> void:
	var total := int(run.twist("dessert", "dash_shot"))
	var done: float = 1.0 - _dash_left / _dash_length
	if _dash_shots > 0 and done >= float(total - _dash_shots) / total:
		_dash_shots -= 1
		var strength: float = 2.0 * run.weapon(PRIMARY).get("least", 0.5)  # nothing you hold is full in a dash
		_use(PRIMARY, strength, strength)


## Dessert effects land on enemies the dash passes through.
func _touch_enemies() -> void:
	var effects := run.cooking.effects("dessert")
	for enemy in _fighters_in(global_position, Data.pixels(_stats.dodge_touch_radius), ENEMY_LAYER):
		if enemy not in _dash_touched:
			_dash_touched.append(enemy)
			attacks.passives.touched(enemy, _dash_way)
			attacks.specials.touched(enemy)
			if not effects.is_empty() and is_instance_valid(enemy) and not enemy.vitals.is_dead():
				deal(Hit.new(0.0, effects, run.cooking.lasting("dessert")), enemy)


## Does nothing, and keeps the potion, if it would be wasted.
func _drink() -> void:
	var useful := run.cooking.has_mix("drink", "hot_toddy") or attacks.specials.wants_potion() or vitals.health < vitals.max_health or run.stat("potion_shield") > vitals.shield or not run.cooking.effects("drink").is_empty()
	if useful and run.use_potion():
		_swallow()
		attacks.specials.drank()


## The second cup of a Hot Chocolate, which costs nothing.
func sip() -> void:
	Feel.sound("block", 1.6)
	Feel.effect("puff", self, Vector2(0, -30), COCOA.lightened(0.4), 0.0, 0.7)
	_swallow()
	attacks.specials.drank(true)


func _swallow() -> void:
	vitals.heal(run.stat("potion_heal"))
	vitals.shield = maxf(vitals.shield, run.stat("potion_shield"))
	if run.cooking.has_mix("drink", "hot_toddy"):
		_twice = int(run.cooking.recipe("hot_toddy").attacks)


func take_hit(hit: Hit) -> float:
	if _safe_left > 0.0 and hit.damage > 0.0:
		attacks.passives.slipped()
	if _safe_left > 0.0 or _hurt_safe > 0.0:
		return 0.0
	if hit.damage > 0.0:
		_hurt_safe = _stats.hurt_safe_seconds
		if not hit.lingers and _evades():
			Feel.evaded(self)
			return 0.0
		if attacks.passives.stands():
			return 0.0
		if shell_left > 0.0:
			shell_left = 0.0
			_shell_wait = run.cooking.recipe("creme_brulee").again
			attacks.flavors.shatter()
			return 0.0
		if blocks > 0:
			blocks -= 1
			Feel.sound("block")
			return 0.0
	var done := super(hit)
	if done > 0.0:
		_suffer(hit, _shares(hit))
		attacks.passives.hurt()
		attacks.specials.hurt(done)
		_hurt_shown = Data.moves.get(run.chef, {}).get("hurt", {}).get("seconds", 0.0)
	return done


func _react(hit: Hit, damage: float) -> void:
	var left := vitals.after_resists(1.0, _shares(hit))
	var most := "blunt"
	for kind: String in left:
		if kind != "blunt" and left[kind] >= left.get(most, 0.0) * 0.6:
			most = kind
	Feel.hurt(self, damage, Feel.HURT_COLOR if most == "blunt" else Color(str(Data.elements.kinds[most].color)))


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
