extends Node
## Does what a weapon does, from any spot: the player's, or a ghost's. One function per weapon
## "kind" in weapons.json. Also does the forms from the meal, so they work with every weapon and with
## each other. Every form has a moment, which it hands to flavors.gd. Weapon hits go through strike().

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Lid := preload("res://scripts/game/lid.gd")
const Bomb := preload("res://scripts/game/bomb.gd")
const Claws := preload("res://scripts/game/claws.gd")
const Leftover := preload("res://scripts/game/leftover.gd")
const PUFFBALL := preload("res://art/effects/puffball.png")
const Jet := preload("res://scripts/game/jet.gd")
const Bloom := preload("res://scripts/game/bloom.gd")
const HotPan := preload("res://scripts/game/hot_pan.gd")
const Roller := preload("res://scripts/game/roller.gd")
const Cream := preload("res://scripts/game/cream.gd")
const Zap := preload("res://scripts/game/zap.gd")
const Flavors := preload("res://scripts/game/flavors.gd")
const Passives := preload("res://scripts/game/passives.gd")
const Specials := preload("res://scripts/game/specials.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const LID_SCENE := preload("res://scenes/lid.tscn")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const PRIMARY := "main_dish"
const GHOST_SWING_COLOR := Color(0.6, 0.6, 1.0, 0.35)
const SLASH_REACH := 45.0  # of the picture, from who swings
const FLOOR_HALF := Vector2(18.4, 9.4)  # tiles from the middle of the room that a bomb can reach
const CHEST := Vector2(0, -12)  # where shots seem to come from. Positions are at the feet.
const RICOCHET_COLOR := Color(1.0, 0.95, 0.5)
const HOMING := 0.5  # how far a shot off a wall may turn to an enemy: 1 is not at all, -1 is right round
## A side hit is the moment of spread. An after hit comes from a form, so it leaves nothing behind,
## or eggs would lay eggs forever.
enum From { MAIN, SIDE, AFTER }

var player: Fighter
var run: RunState
var flavors := Flavors.new()
var passives := Passives.new()
var specials := Specials.new()
var beats: Dictionary[String, int] = {}  # dish -> hits since the last drumbeat
var _plain := false  # the attack that starts now goes without its forms
var sure_crit := false  # the attack that starts now crits, from a Balanced handle
var leaping := false  # the player jumps, and slams it down later
var _sure := false
var _side := 1.0  # which way the next curve goes
var _catches: Array[Dictionary] = []  # swings that still catch shots
var _dazed: Dictionary[int, int] = {}  # enemy -> the frame from which a Heavy handle can stun it again
var ends: Dictionary[String, Dictionary] = {}  # dish -> {spot, frame} of a hit the next one joins up with


## Call before adding it to the player.
func setup(who: Fighter, state: RunState) -> void:
	player = who
	run = state
	flavors.setup(self, who, state)
	add_child(flavors)
	passives.setup(self, who, state)
	add_child(passives)
	specials.setup(self, who, state)
	add_child(specials)


## An attack by the player or a ghost, which only has part of the power. A plain one goes without
## its forms. Returns the thrown lid, if any.
func use(dish: String, who: Node2D, aim: Vector2, goal: Vector2, power: float = 1.0, plain: bool = false) -> Node2D:
	_plain = plain
	_sure = sure_crit
	var weapon := run.weapon(dish)
	var extra := 0 if plain else int(run.twist(dish, "spread"))
	var from := who.global_position
	var lid: Node2D = null
	Feel.sound(weapon.sound, 1.0 if who == player else 1.35)
	match weapon.kind:
		"shot":
			var streams := int(weapon.get("streams", 1))
			var apart := deg_to_rad(weapon.get("degrees", 0.0))
			var edge := apart * (streams - 1) / 2.0
			for i in streams:
				_shoot(dish, weapon, from, aim, goal, apart * i - edge, power, From.MAIN)
			for i in range(1, extra + 1):
				var angle := _side_angle(i, "shot_degrees")
				_shoot(dish, weapon, from, aim, goal, angle + edge * signf(angle), power * _side_power(i), From.SIDE)
			_side = -_side
		"swing":
			_swing(dish, weapon, who, aim, extra, power)
			if weapon.has("catches"):
				_catches.append({"dish": dish, "who": who, "aim": aim, "power": power, "left": float(weapon.catches.seconds), "weapon": weapon})
		"leap":
			if who != player:
				_ghost_leap(dish, weapon, who, aim, goal, power)
			elif not leaping:  # a shot from a dash, or one behind you
				slam(dish, from + aim * Data.pixels(weapon.radius), aim, power, plain)
		"charge":
			if who != player:  # the player's own charge is a movement
				_ghost_charge(dish, weapon, who, aim, power)
		"boomerang":
			for i in extra + 1:
				var thrown := _throw_lid(dish, weapon, who, aim.rotated(_side_angle(i, "shot_degrees")), power * _side_power(i), _from(i))
				lid = thrown if i == 0 else lid
		"bomb":
			for i in extra + 1:
				var beside := Vector2.ZERO if i == 0 else Vector2.from_angle(TAU * i / extra) * Data.pixels(weapon.radius)
				_throw_bomb(dish, weapon, from, goal, beside, power * _side_power(i), _from(i))
	_sure = false
	if plain:
		return lid
	if run.twist(dish, "claws") > 0.0:
		_claws(dish, weapon, from, aim, goal, power)
	if run.twist(dish, "jet") > 0.0:
		_blow_steam(dish, from, aim, power)
	if run.twist(dish, "ball") > 0.0:
		_roll_ball(dish, from, aim, power)
	if run.twist(dish, "cherry") > 0.0:
		_drop_cherry(dish, from, goal, power)
	return lid


## The first one goes straight ahead, then one to each side in turn.
func _side_angle(i: int, key: String) -> float:
	return deg_to_rad(Data.twists.forms.spread[key]) * ceili(i / 2.0) * (1.0 if i % 2 == 1 else -1.0)


func _side_power(i: int) -> float:
	return 1.0 if i == 0 else Data.twists.forms.spread.damage


func _from(i: int) -> From:
	return From.MAIN if i == 0 else From.SIDE


func make_hit(dish: String, direction: Vector2, power: float = 1.0, plain: bool = false) -> Hit:
	var weapon := run.weapon(dish)
	var hit := Hit.new(run.weapon_damage(dish) * power, run.attack_effects(dish), run.cooking.lasting(dish))
	hit.plain = plain
	hit.weight = weapon.weight * power
	hit.push = direction * Data.pixels(weapon.push)
	if dish == PRIMARY:
		hit.through = run.temper().get("through", 0.0)
	var luck: float = run.stat("crit_chance")
	if dish == PRIMARY and run.handle().has("seconds"):  # Balanced
		luck = 100.0 if _sure else 0.0
	if randf() * 100.0 < luck:
		hit.damage *= Data.balance.player.crit_multiplier
		hit.crit = true
	return hit


## Lands a hit and does what the dish's forms do with it. jumps is how many ricochets it has left,
## and been is who it hit before.
func strike(dish: String, hit: Hit, victim: Node2D, jumps: int, from: From = From.MAIN, been: Array[int] = []) -> void:
	var spot := victim.global_position
	if from != From.AFTER:
		hit = specials.sharpen(dish, passives.sharpen(hit, victim), victim)
	if not hit.plain:
		mark(dish, victim)
	player.deal(specials.hold_back(dish, hit, victim) if from != From.AFTER else hit, victim)
	if from != From.AFTER:
		passives.landed(victim, spot)
		if dish == PRIMARY:
			_forged(hit, victim, spot)
		specials.landed(dish, hit, victim, spot)
	flavors.blow_up_dust(spot)
	if hit.plain:
		return
	if from == From.SIDE:
		flavors.moment(dish, "spread", spot, hit.push.normalized(), [victim], hit.damage)
	if jumps > 0:
		_jump(dish, hit, victim, spot, jumps, been + ([victim.get_instance_id()] as Array[int]))
	if from != From.AFTER:
		_leave_behind(dish, spot, hit.damage)
		_grow_bloom(dish, spot, hit.damage)
		_beat(dish, spot, hit.damage)
		_join(dish, spot, hit.damage)


## What the temper and handle of the primary do to whoever it hits. Not a form, so it always works.
func _forged(hit: Hit, victim: Node2D, spot: Vector2) -> void:
	var temper := run.temper()
	if temper.has("share"):
		var next := nearest(spot, [victim.get_instance_id()] as Array[int], Data.pixels(temper.reach))
		if next != null:
			var zap := Zap.new()
			zap.setup(spot + CHEST, next.global_position + CHEST, Color(str(Data.elements.kinds.lightning.color)))
			add(zap)
			var jump := Hit.new(hit.damage * temper.share)
			jump.kind = "lightning"
			player.deal(jump, next)
	var grip := run.handle()
	if grip.has("stun") and is_instance_valid(victim) and not victim.vitals.is_dead() and victim.has_method("stun"):
		var now := Engine.get_physics_frames()
		if now >= _dazed.get(victim.get_instance_id(), 0):
			_dazed[victim.get_instance_id()] = now + int(grip.again * Engine.physics_ticks_per_second)
			victim.stun(grip.stun)


func ricochets(dish: String) -> int:
	return int(run.twist(dish, "ricochet"))


func _shoot(dish: String, weapon: Dictionary, from: Vector2, aim: Vector2, goal: Vector2, angle: float, power: float, how: From) -> void:
	var direction := aim.rotated(angle)
	var hit := make_hit(dish, direction, power, _plain)
	var jumps := 0 if _plain else ricochets(dish)
	var shot := _shot(dish, from, direction, hit, weapon.speed, weapon.range, jumps, how)
	if weapon.has("art"):
		shot.texture = Data.weapon_art(weapon.art)
	elif dish == PRIMARY and run.fitted("temper") != Data.parts.start.temper:
		shot.tint = Color(str(Data.elements.kinds[run.fitted("temper")].color))
	shot.pierces = weapon.get("pierces", false)
	if weapon.has("hold"):
		shot.radius = lerpf(weapon.small, weapon.big, clampf(power, 0.0, 1.0))
	if weapon.has("splash"):
		shot.on_hit = func(victim: Node2D) -> void:
			var spot := victim.global_position
			var around := by_distance(spot, [victim.get_instance_id()] as Array[int], Data.pixels(weapon.splash) * clampf(power, 0.4, 1.0))
			flavors._show("splash", spot, Data.pixels(weapon.splash) * clampf(power, 0.4, 1.0), Color(0.95, 0.6, 0.3))
			strike(dish, hit, victim, shot.bounces, how)
			for other in around:
				if is_instance_valid(other) and not other.vitals.is_dead():
					strike(dish, hit, other, 0, how)
	if weapon.has("bend"):
		var way := (goal - CHEST - from).limit_length(Data.pixels(weapon.range) * 0.8)
		if way.length() > Data.TILE_PIXELS:
			shot.bend_to(from + way.rotated(angle), weapon.bend * _side)
	add(shot)


## A shot that ricochets off walls, towards an enemy if one is about that way.
func _shot(dish: String, from: Vector2, direction: Vector2, hit: Hit, speed: float, reach: float, jumps: int, how: From, been: Array[int] = []) -> Shot:
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(player, direction, hit, speed, reach, Fighter.ENEMY_LAYER)
	shot.bounces = jumps
	shot.on_hit = func(victim: Node2D) -> void: strike(dish, hit, victim, shot.bounces, how, been)
	shot.turn = func(spot: Vector2, way: Vector2) -> Vector2:
		var next := nearest(spot, [], Data.pixels(Data.twists.forms.ricochet.reach), way)
		if next != null:
			way = spot.direction_to(next.global_position)
		flavors.moment(dish, "ricochet", spot, way, [], hit.damage)
		return way
	shot.position = from
	return shot


## Goes to someone new if it can, or else back and forth.
func _jump(dish: String, hit: Hit, victim: Node2D, from: Vector2, jumps: int, been: Array[int]) -> void:
	var rules: Dictionary = Data.twists.forms.ricochet
	var reach := Data.pixels(rules.reach)
	var next := nearest(from, been, reach)
	if next == null:
		next = nearest(from, [victim.get_instance_id()], reach)
	var direction := hit.push.normalized() if next == null else from.direction_to(next.global_position)
	if next != null:
		var weaker: Hit = hit.times(rules.damage)
		weaker.push = direction * hit.push.length() * 0.5
		weaker.weight = minf(hit.weight, 0.3)
		var shot := _shot(dish, from, direction, weaker, rules.speed, rules.reach, jumps - 1, From.AFTER, been)
		shot.ignore = [victim.get_rid()]
		shot.tint = RICOCHET_COLOR
		add(shot)
		Feel.sound("block", 1.6)
	flavors.moment(dish, "ricochet", from, direction, [victim], hit.damage)


## The nearest enemy in sight of a spot. With a direction, only those roughly that way.
func nearest(spot: Vector2, except: Array[int], reach: float, way: Vector2 = Vector2.ZERO) -> Node2D:
	var found := by_distance(spot, except, reach)
	for enemy in found:
		if way == Vector2.ZERO or way.dot(spot.direction_to(enemy.global_position)) >= HOMING:
			return enemy
	return null


## Everyone alive in sight of a spot, nearest first.
func by_distance(spot: Vector2, except: Array[int], reach: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for enemy in player._fighters_seen_from(spot, spot, reach, Fighter.ENEMY_LAYER):
		if enemy.get_instance_id() not in except and not enemy.vitals.is_dead() and not enemy.is_queued_for_deletion():
			found.append(enemy)
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool: return spot.distance_squared_to(a.global_position) < spot.distance_squared_to(b.global_position))
	return found


func _swing(dish: String, weapon: Dictionary, who: Node2D, aim: Vector2, extra: int, power: float) -> void:
	var hit_already: Array[Node2D] = []
	for i in extra + 1:
		var angle := _side_angle(i, "swing_degrees")
		if absf(angle) > PI:
			break  # all the way round
		var direction := aim.rotated(angle)
		var centre := who.global_position + direction * Data.pixels(weapon.forward)
		Feel.effect("slash", who, CHEST, Color.WHITE if who == player else GHOST_SWING_COLOR, direction.angle(), Data.pixels(weapon.forward + weapon.radius) / SLASH_REACH)
		for enemy in player._fighters_seen_from(who.global_position, centre, Data.pixels(weapon.radius), Fighter.ENEMY_LAYER):
			if enemy not in hit_already:
				hit_already.append(enemy)
				var hit := make_hit(dish, direction, power * _side_power(i), _plain)
				hit.from = who.global_position
				strike(dish, hit, enemy, ricochets(dish), _from(i))


## Comes down here, and hits everyone around. With spread there is more of it beside that.
func slam(dish: String, spot: Vector2, aim: Vector2, power: float, plain: bool) -> void:
	var weapon := run.weapon(dish)
	var extra := 0 if plain else int(run.twist(dish, "spread"))
	var radius := Data.pixels(weapon.radius)
	var hit_already: Array[Node2D] = []
	Feel.sound("heavy_hit", 0.8)
	for i in extra + 1:
		var centre := spot if i == 0 else spot + aim.rotated(TAU * i / extra) * radius
		flavors._show("puff", centre, radius, Color(0.95, 0.88, 0.75))
		for enemy in player._fighters_seen_from(spot, centre, radius, Fighter.ENEMY_LAYER):
			if enemy not in hit_already:
				hit_already.append(enemy)
				var hit := make_hit(dish, spot.direction_to(enemy.global_position), power * _side_power(i), plain)
				hit.from = spot
				strike(dish, hit, enemy, ricochets(dish), _from(i))


func _ghost_leap(dish: String, weapon: Dictionary, ghost: Node2D, aim: Vector2, goal: Vector2, power: float) -> void:
	var from := ghost.global_position
	var end := from + (goal - CHEST - from).limit_length(Data.pixels(weapon.distance))
	var wall := player.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, end, Fighter.WORLD_LAYER))
	if not wall.is_empty():
		end = from + aim * maxf(from.distance_to(wall.position) - 14.0, 0.0)
	var plain := _plain
	var jump := ghost.create_tween()
	jump.tween_property(ghost, "global_position", end, weapon.seconds)
	jump.tween_callback(func() -> void: slam(dish, end, aim, power, plain))


func _physics_process(delta: float) -> void:
	for swing in _catches.duplicate():
		swing.left -= delta
		if swing.left <= 0.0 or not is_instance_valid(swing.who):
			_catches.erase(swing)
		else:
			_catch(swing)


## Enemy shots in reach of the swing go back where it points.
func _catch(swing: Dictionary) -> void:
	var weapon: Dictionary = swing.weapon
	var centre: Vector2 = swing.who.global_position + swing.aim * Data.pixels(weapon.forward)
	for shot in get_tree().get_nodes_in_group("shots"):
		if shot is not Shot or not shot.is_at_player() or shot.is_queued_for_deletion() or shot.global_position.distance_to(centre) > Data.pixels(weapon.radius):
			continue
		var hit := make_hit(swing.dish, swing.aim, swing.power * weapon.catches.share, true)
		var back := _shot(swing.dish, shot.global_position, swing.aim, hit, weapon.catches.speed, weapon.catches.range, 0, From.AFTER)
		back.tint = RICOCHET_COLOR
		shot.queue_free()
		add(back)
		Feel.sound("block", 1.2)


## One hit of a charge. With spread, every one counts as a side hit, since there is no other.
func charge_into(dish: String, enemy: Node2D, from: Vector2, aim: Vector2, power: float = 1.0, plain: bool = false) -> void:
	var hit := make_hit(dish, aim, power, plain)
	hit.from = from
	strike(dish, hit, enemy, ricochets(dish), From.SIDE if not plain and run.twist(dish, "spread") > 0.0 else From.MAIN)


func charge_radius(dish: String, plain: bool = false) -> float:
	return Data.pixels(run.weapon(dish).radius) * (1.0 + (0.0 if plain else Data.twists.forms.spread.wider_charge * run.twist(dish, "spread")))


## Hits everyone on the way at once, and the ghost ends up at the other end.
func _ghost_charge(dish: String, weapon: Dictionary, ghost: Node2D, aim: Vector2, power: float) -> void:
	var from := ghost.global_position
	var end := from + aim * Data.pixels(weapon.distance)
	var wall := player.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, end, Fighter.WORLD_LAYER))
	if not wall.is_empty():
		end = from + aim * maxf(from.distance_to(wall.position) - 14.0, 0.0)
	var hit_already: Array[Node2D] = []
	var plain := _plain
	var radius := charge_radius(dish, plain)
	for i in ceili(from.distance_to(end) / radius) + 1:
		for enemy in player._fighters_seen_from(from, from.move_toward(end, i * radius), radius, Fighter.ENEMY_LAYER):
			if enemy not in hit_already:
				hit_already.append(enemy)
				charge_into(dish, enemy, from, aim, power, plain)
	ghost.create_tween().tween_property(ghost, "global_position", end, weapon.seconds)


func _throw_lid(dish: String, weapon: Dictionary, who: Node2D, direction: Vector2, power: float, how: From) -> Lid:
	var lid: Lid = LID_SCENE.instantiate()
	var plain := _plain
	var sure := _sure
	if weapon.has("art"):
		lid.get_node("Sprite").texture = Data.weapon_art(weapon.art)
	lid.setup(who, direction, weapon.speed, weapon.range, func(victim: Node2D, spot: Vector2) -> void:
		# Away from the thrower both ways, so it never drags anyone closer.
		var away := who if is_instance_valid(who) else player
		_sure = sure
		var hit := make_hit(dish, away.global_position.direction_to(victim.global_position), power, plain)
		_sure = false
		hit.from = spot
		strike(dish, hit, victim, ricochets(dish), how))
	lid.position = who.global_position
	add(lid)
	return lid


func _throw_bomb(dish: String, weapon: Dictionary, from: Vector2, goal: Vector2, beside: Vector2, power: float, how: From) -> void:
	var edge := FLOOR_HALF * Data.TILE_PIXELS
	var middle: Vector2 = player.room_centre
	var spot := from + (goal - from).limit_length(Data.pixels(weapon.range)) + beside
	var plain := _plain
	var hit_from_above := func(direction: Vector2) -> Hit: return make_hit(dish, direction, power, plain)
	explode(dish, spot.clamp(middle - edge, middle + edge), from + CHEST, weapon.seconds, Data.pixels(weapon.radius), hit_from_above, ricochets(dish), how)


## Lands somewhere after a while, and hits everyone around it. make takes a direction and returns the
## hit. after gets the spot and everyone it hit.
func explode(dish: String, spot: Vector2, thrown_from: Vector2, seconds: float, radius: float, make: Callable, jumps: int, how: From, after: Callable = Callable()) -> Bomb:
	var bomb: Bomb = BOMB_SCENE.instantiate()
	bomb.position = spot
	bomb.setup(thrown_from, seconds, radius, func(centre: Vector2) -> void:
		Feel.sound("explode")
		specials.exploded(centre, radius)
		var victims := player._fighters_seen_from(centre, centre, radius, Fighter.ENEMY_LAYER)
		for enemy in victims:
			strike(dish, make.call(centre.direction_to(enemy.global_position)), enemy, jumps, how)
		if after.is_valid():
			after.call(centre, victims))
	add(bomb)
	return bomb


## The explosion of a form, which is one of its moments. extra runs after the flavors.
func form_blast(dish: String, form: String, spot: Vector2, seconds: float, radius: float, damage: float, push: float, extra: Callable = Callable()) -> void:
	var make := func(direction: Vector2) -> Hit:
		var hit := Hit.new(damage)
		hit.push = direction * Data.pixels(push)
		hit.weight = 0.4
		return hit
	var after := func(centre: Vector2, victims: Array) -> void:
		flavors.moment(dish, form, centre, Vector2.ZERO, victims, damage)
		if extra.is_valid():
			extra.call(centre)
	explode(dish, spot, spot, seconds, Data.pixels(radius), make, 0, From.AFTER, after).get_node("Sprite").visible = false


## Whatever finishes an enemy off, it explodes once it has been hit by an attack with that form.
## The explosion marks others in turn, so a crowd can go off one after the other.
func mark(dish: String, victim: Node2D) -> void:
	specials.mark(dish, victim)
	if run.twist(dish, "burst") > 0.0 and not victim.has_meta("bursts"):
		victim.set_meta("bursts", true)
		victim.died.connect(_burst.bind(dish, victim))
	if run.twist(dish, "feast") > 0.0 and not victim.has_meta("feast"):
		victim.set_meta("feast", true)
		victim.died.connect(_feast.bind(dish, victim))
	if run.cooking.has_mix(dish, "shakshuka") and not victim.has_meta("shakshuka"):
		victim.set_meta("shakshuka", true)
		victim.died.connect(_leave_pan.bind(dish, victim))


## A kill heals you, and is a moment for the flavors. Everyone only dies once, so it ends.
func _feast(dish: String, victim: Node2D) -> void:
	var spot := victim.global_position
	player.vitals.heal(run.twist(dish, "feast"))
	flavors.later(Data.twists.forms.feast.delay, func() -> void:
		flavors.moment(dish, "feast", spot, Vector2.ZERO, [], run.weapon_damage(dish)))


## The oldest one goes if there are too many. Never two on top of each other.
func _leave_pan(dish: String, victim: Node2D) -> void:
	if not run.cooking.has_mix(dish, "shakshuka"):
		return
	var rules: Dictionary = run.cooking.recipe("shakshuka")
	var pans := get_tree().get_nodes_in_group(HotPan.PANS).filter(func(pan: Node) -> bool: return not pan.is_queued_for_deletion())
	for pan: HotPan in pans:
		if pan.holds(victim.global_position):
			pan.queue_free()
			pans.erase(pan)
			break
	if pans.size() >= int(rules.most):
		pans[0].queue_free()
	var fresh := HotPan.new()
	fresh.setup(victim.global_position, player, rules.seconds, Data.pixels(rules.radius), rules.speed)
	add(fresh)


func _burst(dish: String, victim: Node2D) -> void:
	var size := run.twist(dish, "burst")
	if size <= 0.0:
		return
	if victim.has_meta("in_chowder"):
		size += run.cooking.recipe("chowder").bigger
	var rules: Dictionary = Data.twists.forms.burst
	var damage: float = run.stat("attack_damage") * rules.damage
	form_blast(dish, "burst", victim.global_position, rules.delay, rules.radius + rules.radius_per_size * size, damage, rules.push,
			_throw_kernels.bind(dish, damage) if run.cooking.has_mix(dish, "popcorn") else Callable())


func _throw_kernels(centre: Vector2, dish: String, damage: float) -> void:
	var rules: Dictionary = run.cooking.recipe("popcorn")
	var turn := randf() * TAU
	for i in int(rules.kernels):
		var spot := centre + Vector2.from_angle(turn + TAU * i / rules.kernels) * Data.pixels(rules.distance)
		var make := func(direction: Vector2) -> Hit:
			var hit := Hit.new(damage * rules.damage)
			hit.push = direction * Data.pixels(60)
			return hit
		var kernel := explode(dish, spot, centre, rules.seconds, Data.pixels(rules.radius), make, 0, From.AFTER)
		kernel.get_node("Sprite").texture = Data.icon("corn")
		kernel.get_node("Sprite").scale = Vector2.ONE * 0.6


## Eggs and puffballs, where a weapon hits.
func _leave_behind(dish: String, spot: Vector2, damage: float) -> void:
	for form: String in ["eggs", "puffballs"]:
		var most := int(run.twist(dish, form))
		var group := form + "/" + dish
		if most == 0 or get_tree().get_nodes_in_group(group).size() >= most:
			continue
		var rules: Dictionary = Data.twists.forms[form]
		var thing := Leftover.new()
		var go := func(centre: Vector2) -> void:
			form_blast(dish, form, centre, 0.01, rules.radius, damage * rules.damage, rules.push)
		var away := Vector2.from_angle(randf() * TAU) * 14.0
		thing.setup(spot + away, PUFFBALL if form == "puffballs" else Data.icon(rules.ingredient), rules.seconds, go, Data.pixels(rules.get("step_radius", 0.0)), rules.get("arms_after", 0.0))
		thing.add_to_group(group)
		add(thing)


## A flower that shoots at the nearest enemy for a while. Its shots leave nothing behind.
func _grow_bloom(dish: String, spot: Vector2, damage: float) -> void:
	var group := "blooms/" + dish
	if get_tree().get_nodes_in_group(group).size() >= int(run.twist(dish, "blooms")):
		return
	var rules: Dictionary = Data.twists.forms.blooms
	var bloom := Bloom.new()
	bloom.setup(spot + Vector2.from_angle(randf() * TAU) * 18.0, rules.seconds, rules.interval, func(from: Vector2) -> void:
		var target := nearest(from, [], Data.pixels(rules.reach))
		if target == null:
			return
		var way := from.direction_to(target.global_position)
		var hit := Hit.new(damage * rules.damage)
		hit.push = way * 4.0
		var shot := _shot(dish, from, way, hit, rules.speed, rules.reach, 0, From.AFTER)
		shot.tint = Bloom.PETALS
		shot.on_hit = func(victim: Node2D) -> void:
			var where := victim.global_position
			strike(dish, hit, victim, 0, From.AFTER)
			flavors.moment(dish, "blooms", where, way, [victim], hit.damage)
		add(shot))
	bloom.add_to_group(group)
	add(bloom)


## They meet where you aim, or as far that way as the weapon reaches.
func _claws(dish: String, weapon: Dictionary, from: Vector2, aim: Vector2, goal: Vector2, power: float) -> void:
	var rules: Dictionary = Data.twists.forms.claws
	var shortest := Data.pixels(rules.shortest)
	var reach := Data.pixels(weapon.get("range", weapon.get("distance", weapon.get("forward", 0.0) + weapon.get("radius", 0.0))))
	var spot := from + aim * clampf(from.distance_to(goal), shortest, maxf(reach, shortest))
	var wall := player.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, spot, Fighter.WORLD_LAYER))
	if not wall.is_empty():
		spot = wall.position - aim * 6.0
	var radius: float = Data.pixels(rules.radius + rules.radius_per_size * run.twist(dish, "claws"))
	var passed: Array[int] = []
	var on_pass := func(where: Vector2) -> void:
		for enemy in player._fighters_seen_from(where, where, Data.pixels(rules.pass_radius), Fighter.ENEMY_LAYER):
			if enemy.get_instance_id() not in passed:
				passed.append(enemy.get_instance_id())
				var hit := make_hit(dish, where.direction_to(spot), power * rules.pass_damage)
				hit.weight = 0.1
				strike(dish, hit, enemy, 0, From.AFTER)
	var on_snap := func(where: Vector2) -> void:
		Feel.sound("block", 0.8)
		var victims := player._fighters_seen_from(where, where, radius, Fighter.ENEMY_LAYER)
		for enemy in victims:
			var hit := make_hit(dish, enemy.global_position.direction_to(where), power * rules.damage)
			hit.push = (where - enemy.global_position) * 0.5
			strike(dish, hit, enemy, 0, From.AFTER)
		flavors.moment(dish, "claws", where, aim, victims, run.weapon_damage(dish) * power * rules.damage)
	var claws := Claws.new()
	claws.setup(from, spot, rules.bow, rules.seconds, radius, on_pass, on_snap)
	add(claws)


## One at a time per dish, however fast the weapon is.
func _blow_steam(dish: String, from: Vector2, aim: Vector2, power: float) -> void:
	var group := "jets/" + dish
	if not get_tree().get_nodes_in_group(group).is_empty():
		return
	var rules: Dictionary = Data.twists.forms.jet
	var jet := Jet.new()
	jet.setup(from, aim, run.twist(dish, "jet") * Data.TILE_PIXELS, rules.seconds, rules.again, func(enemy: Node2D, way: Vector2) -> void:
		var hit := make_hit(dish, way, power * rules.damage)
		hit.push = way * Data.pixels(rules.push)
		hit.weight = 0.1
		strike(dish, hit, enemy, 0, From.AFTER),
	func(end: Vector2, touched: Array[Node2D]) -> void:
		flavors.moment(dish, "jet", end, aim, touched, run.weapon_damage(dish) * power))
	jet.add_to_group(group)
	add(jet)


## Every third hit, whoever it's on.
func _beat(dish: String, spot: Vector2, damage: float) -> void:
	var size := run.twist(dish, "beat")
	if size <= 0.0:
		return
	var rules: Dictionary = Data.twists.forms.beat
	beats[dish] = beats.get(dish, 0) + 1
	if beats[dish] < int(rules.hits):
		return
	beats[dish] = 0
	form_blast(dish, "beat", spot, 0.05, rules.radius + rules.radius_per_size * size, damage * rules.damage, rules.push)


## A line of cream between this hit and the one before, if that wasn't too long ago.
func _join(dish: String, spot: Vector2, damage: float) -> void:
	var size := run.twist(dish, "line")
	if size <= 0.0:
		return
	var rules: Dictionary = Data.twists.forms.line
	var frame := Engine.get_physics_frames()
	var last: Dictionary = ends.get(dish, {})
	if last.is_empty() or frame - last.frame > rules.remembers * Engine.physics_ticks_per_second:
		ends[dish] = {"spot": spot, "frame": frame}
		return
	ends.erase(dish)
	var from: Vector2 = last.spot
	var width := Data.pixels(rules.width + rules.width_per_size * size)
	var cream := Cream.new()
	cream.setup(from, spot, width, rules.seconds)
	add(cream)
	var victims: Array[Node2D] = []
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		var near := Geometry2D.get_closest_point_to_segment(enemy.global_position, from, spot)
		if enemy.collision_layer & Fighter.ENEMY_LAYER and not enemy.vitals.is_dead() and near.distance_to(enemy.global_position) <= width / 2.0 + 10.0:
			victims.append(enemy)
	for enemy in victims:
		if is_instance_valid(enemy) and not enemy.vitals.is_dead():
			strike(dish, Hit.new(damage * rules.damage), enemy, 0, From.AFTER)
	flavors.moment(dish, "line", from.lerp(spot, 0.5), from.direction_to(spot), victims, damage * rules.damage)


## One at a time per dish. Without anyone near it falls where you aim.
func _drop_cherry(dish: String, from: Vector2, goal: Vector2, power: float) -> void:
	var group := "cherries/" + dish
	if not get_tree().get_nodes_in_group(group).is_empty():
		return
	var rules: Dictionary = Data.twists.forms.cherry
	var best: Node2D = null
	for enemy in by_distance(from, [], Data.pixels(rules.reach)):
		if best == null or enemy.vitals.health > best.vitals.health:
			best = enemy
	var edge := FLOOR_HALF * Data.TILE_PIXELS
	var middle: Vector2 = player.room_centre
	var spot := best.global_position if best != null else (from + (goal - from).limit_length(Data.pixels(rules.reach))).clamp(middle - edge, middle + edge)
	var make := func(direction: Vector2) -> Hit:
		var hit := make_hit(dish, direction, power * rules.damage)
		hit.push = direction * Data.pixels(rules.push)
		hit.weight = 0.4
		return hit
	var radius := Data.pixels(rules.radius + rules.radius_per_size * run.twist(dish, "cherry"))
	var cherry := explode(dish, spot, spot + Vector2(0, -170), rules.seconds, radius, make, 0, From.AFTER, func(centre: Vector2, victims: Array) -> void:
		flavors.moment(dish, "cherry", centre, Vector2.ZERO, victims, run.weapon_damage(dish) * power * rules.damage))
	cherry.get_node("Sprite").texture = Data.icon("queens_cherry")
	cherry.add_to_group(group)


## One at a time per dish, like the steam.
func _roll_ball(dish: String, from: Vector2, aim: Vector2, power: float) -> void:
	var group := "balls/" + dish
	if not get_tree().get_nodes_in_group(group).is_empty():
		return
	var rules: Dictionary = Data.twists.forms.ball
	var ball := Roller.new()
	var radius := Data.pixels(rules.radius + rules.radius_per_size * run.twist(dish, "ball"))
	ball.setup(from, aim, Data.pixels(rules.speed), rules.seconds, radius, rules.grows, func(enemy: Node2D, way: Vector2, grown: float) -> void:
		var hit := make_hit(dish, way, power * rules.damage * grown)
		hit.push = way * Data.pixels(rules.push)
		hit.weight = 0.3
		strike(dish, hit, enemy, 0, From.AFTER),
	func(end: Vector2, touched: Array[Node2D]) -> void:
		Feel.sound("explode", 1.5)
		specials.exploded(end, radius)
		flavors.moment(dish, "ball", end, aim, touched, run.weapon_damage(dish) * power))
	ball.add_to_group(group)
	add(ball)


func add(node: Node2D) -> void:
	player.get_parent().add_child(node)
