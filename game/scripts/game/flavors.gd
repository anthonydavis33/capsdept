extends Node
## What flavors do at a moment: the bounce of a ricochet, the hatching of an egg, a dash, a few
## steps. One function per flavor in twists.json. What a flavor does never sets off another moment,
## so nothing goes on forever.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Patch := preload("res://scripts/game/patch.gd")
const Strings := preload("res://scripts/game/strings.gd")
const Imp := preload("res://scripts/game/imp.gd")
const Spines := preload("res://scripts/game/spines.gd")
const Doughball := preload("res://scripts/game/doughball.gd")
const Whirl := preload("res://scripts/game/whirl.gd")
const ClosingRing := preload("res://scripts/game/closing_ring.gd")
const Treat := preload("res://scripts/game/treat.gd")
const Effect := preload("res://scripts/game/effect.gd")
const Wave := preload("res://scripts/game/wave.gd")
const Noodles := preload("res://scripts/game/noodles.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const SHOTS := "flavor_shots"
const ECHOES := "echoes"
const DUST := "dust"
const ATTACKS := ["main_dish", "appetizer"]
const POISON := Color(0.6, 0.25, 0.9, 0.6)
const ACID := Color(0.65, 0.95, 0.15, 0.5)
const FIRE := Color(0.15, 0.6, 1.0, 0.7)  # blue, so it isn't mistaken for an enemy's fire
const BUTTER := Color(1.0, 0.9, 0.45, 0.6)
const HONEY := Color(1.0, 0.65, 0.05, 0.7)
const STINK := Color(0.65, 0.78, 0.35, 0.8)
const STINK_COLOR := Color(0.75, 0.88, 0.45, 0.9)
const DIRT := Color(0.36, 0.23, 0.15, 0.9)
const SNEEZE := Color(0.92, 0.82, 0.72, 0.9)
const WHIRL := Color(0.25, 0.65, 0.95, 0.4)
const WINE := Color(0.72, 0.14, 0.34, 0.95)
const CACTUS := Color(0.45, 0.75, 0.25, 0.4)
const FLOUR := Color(1.0, 0.97, 0.9, 0.85)
const FLOUR_BLAST := Color(1.0, 0.8, 0.45, 0.75)
const SUGAR := Color(1.0, 0.66, 0.2, 0.95)
const RING_COLOR := Color(0.9, 0.6, 1.0)
const HONEY_COLOR := Color(1.0, 0.7, 0.2)
const TRAIL_STEP := 24.0  # pixels between patches
const HEAVY := 0.7  # stops whoever it pushes

signal acted(form: String, flavors: Array[String])

var player: Fighter
var _shoved: Dictionary[int, int] = {}  # enemy -> the frame from which it can be sent off again
var run: RunState
var _attacks: Node  # attacks.gd
var _walked: Dictionary[String, float] = {}  # flavor -> pixels since it last did something


## Call before adding it to the tree.
func setup(attacks: Node, who: Fighter, state: RunState) -> void:
	_attacks = attacks
	player = who
	run = state


## The moment of a form. way is where it's heading, or zero. victims are the enemies it's about,
## and amount is the damage of the hit behind it.
func moment(dish: String, form: String, spot: Vector2, way: Vector2, victims: Array, amount: float) -> void:
	var ids := run.cooking.flavors(dish)
	if not ids.is_empty():
		_act(dish, form, ids, spot, way, victims, amount)


func dashed(direction: Vector2) -> void:
	moment("dessert", "dash", player.global_position, direction, [], run.stat("attack_damage"))


func ghost_faded(ghost: Node2D) -> void:
	moment("dessert", "ghost", ghost.global_position, Vector2.ZERO, [], run.stat("attack_damage"))
	if run.twist("dessert", "dash_shot") > 0.0:
		var enemy: Node2D = _attacks.nearest(ghost.global_position, [] as Array[int], Data.pixels(1200))
		if enemy != null:
			_attacks.use("main_dish", ghost, ghost.global_position.direction_to(enemy.global_position), enemy.global_position, Data.twists.forms.ghost.damage, run.has_passive("slow_cooker"))


## Each flavor in Side has its own number of steps.
func walked(way: Vector2) -> void:
	var due: Array[String] = []
	for id in run.cooking.flavors("side"):
		_walked[id] = _walked.get(id, 0.0) + way.length()
		if _walked[id] >= Data.pixels(Data.twists.flavors[id].step_gap):
			_walked[id] = 0.0
			due.append(id)
	if not due.is_empty():
		_act("side", "steps", due, player.global_position, way.normalized(), [], run.stat("attack_damage"))


## Salt does it all again a moment later, and hits a little by itself.
func _act(dish: String, form: String, ids: Array[String], spot: Vector2, way: Vector2, victims: Array, amount: float) -> void:
	acted.emit(form, ids)
	if form == "ricochet" and run.cooking.has_mix(dish, "bouillabaisse"):
		_send_wave(dish, spot, way, amount)
	elif form == "eggs" and run.cooking.has_mix(dish, "carbonara"):
		_gather(spot)
	_do(dish, form, ids, spot, way, victims, amount)
	if "echo" not in ids:
		return
	var rules: Dictionary = Data.twists.flavors.echo
	for i in int(run.twist(dish, "echo")):
		if get_tree().get_nodes_in_group(ECHOES).size() >= int(Data.twists.most_echoes):
			return
		later(rules.delay * (i + 1), func() -> void:
			_show("salt", spot, Data.pixels(rules.radius))
			for enemy in _near(spot, rules.radius):
				_hurt(dish, Hit.new(amount * rules.damage), enemy)
			_do(dish, form, ids, spot, way, victims, amount), ECHOES)


func _do(dish: String, form: String, ids: Array[String], spot: Vector2, way: Vector2, all_victims: Array, amount: float) -> void:
	var victims: Array[Node2D] = []
	for victim: Variant in all_victims:
		if is_instance_valid(victim) and not victim.is_queued_for_deletion() and not victim.vitals.is_dead():
			victims.append(victim)
	for id in ids:
		var level := run.twist(dish, id)  # 0 if the meal has changed since
		if level <= 0.0:
			continue
		var rules: Dictionary = Data.twists.flavors[id]
		match id:
			"poison_trail": _poison_trail(dish, form, rules, level, spot, way, amount)
			"acid_puddle": _acid_puddle(dish, form, rules, level, spot)
			"sticky": _sticky(dish, rules, level, spot, victims, amount)
			"fire_patch": _fire_patch(dish, form, rules, level, spot, amount)
			"sneeze": _sneeze(dish, rules, level, spot, way, amount)
			"ring": _ring(dish, rules, level, spot, victims, amount)
			"butter": _butter(dish, rules, level, spot, amount)
			"strings": _strings(dish, form, rules, level, spot, victims)
			"stink": _stink(dish, form, rules, level, spot, amount)
			"dig": _dig(dish, rules, level, spot, victims, amount)
			"roll": _roll(dish, rules, level, spot, way, victims, amount)
			"whirlpool": _whirlpool(form, rules, level, spot)
			"tipsy": _tipsy(dish, rules, level, spot, victims, amount)
			"spines": _spines(dish, rules, level, spot, victims, amount)
			"frost": _frost(dish, rules, level, spot, victims)
			"cactus": _cactus(dish, rules, level, spot, amount)
			"sting": _sting(dish, rules, level, spot, victims, amount)
			"twister": _twister(dish, rules, level, spot, way, victims, amount)
			"coil": _coil(dish, rules, level, spot, amount)
			"mirror": _mirror(dish, rules, level, spot, amount)
			"rush": player.rush(level, rules.speed)
			"frosting": _frosting(dish, rules, level, spot)
			"dust": _dust(dish, rules, level, spot, amount)
			"doughballs": _doughballs(dish, rules, level, spot, victims, amount)


## Along the way it's heading, or one bigger puddle if it isn't heading anywhere.
func _poison_trail(dish: String, form: String, rules: Dictionary, seconds: float, spot: Vector2, way: Vector2, amount: float) -> void:
	var chowder := run.cooking.has_mix(dish, "chowder")
	var touch := func(enemy: Node2D) -> void:
		if chowder:
			_attacks.mark(dish, enemy)
			enemy.set_meta("in_chowder", true)
		_hurt(dish, Hit.new(rules.damage, ["poison"] as Array[String]), enemy)
	var radius: float = Data.pixels(rules.radius)
	if form == "steps":
		_patch(spot, seconds, radius, POISON, touch, rules.again)
	elif way == Vector2.ZERO:
		_patch(spot, seconds, radius * 2.0, POISON, touch, rules.again)
	else:
		_trail(spot, spot + way * Data.pixels(rules.length), radius, POISON, seconds, touch, rules.again)


func _acid_puddle(dish: String, form: String, rules: Dictionary, seconds: float, spot: Vector2) -> void:
	_patch(spot, seconds, _size(rules, form), ACID, func(enemy: Node2D) -> void:
		_hurt(dish, Hit.new(0.0, ["acid"] as Array[String]), enemy), rules.again)


func _fire_patch(dish: String, form: String, rules: Dictionary, seconds: float, spot: Vector2, amount: float) -> void:
	_patch(spot, seconds, _size(rules, form), FIRE, func(enemy: Node2D) -> void:
		_hurt(dish, Hit.new(rules.damage, ["fire"] as Array[String]), enemy), INF, "fire")
	var imps: Dictionary = run.cooking.recipe("deviled_egg")
	if form == "eggs" and run.cooking.has_mix(dish, "deviled_egg") and get_tree().get_nodes_in_group(Imp.IMPS).size() < int(imps.most):
		var imp := Imp.new()
		imp.setup(spot, imps, func(enemy: Node2D) -> void:
			Feel.sound("hit", 1.4)
			_hurt(dish, Hit.new(amount * imps.damage, ["fire"] as Array[String]), enemy))
		_attacks.add(imp)


## Sticks whoever is there, or leaves a blob of honey if nobody is. Then flies to the nearest other
## enemy and sticks it too.
func _sticky(dish: String, rules: Dictionary, seconds: float, spot: Vector2, victims: Array[Node2D], amount: float) -> void:
	for victim in victims:
		_stick(victim, seconds)
	if victims.is_empty():
		_patch(spot, rules.seconds, Data.pixels(rules.radius), HONEY, func(enemy: Node2D) -> void: _stick(enemy, seconds))
	var next: Node2D = _attacks.nearest(spot, _ids(victims), Data.pixels(rules.reach))
	if next == null:
		return
	var direction := spot.direction_to(next.global_position)
	var shot := _shot(dish, spot, direction, Hit.new(amount * rules.damage), rules.speed, rules.reach, victims, func(enemy: Node2D) -> void:
		if not run.cooking.has_mix(dish, "sticky_shell"):
			_stick(enemy, seconds)
			return
		_push(enemy, (spot - enemy.global_position) * rules.pull)
		later(Fighter.PUSH_SECONDS, func() -> void:
			if is_instance_valid(enemy):
				_stick(enemy, seconds)))
	if shot != null:
		shot.tint = HONEY_COLOR
		_attacks.add(shot)


func _stick(enemy: Node2D, seconds: float) -> void:
	if enemy.has_method("stick"):
		enemy.stick(seconds)


## Not with every hit, or they'd be out of reach before you can hurt them.
func _can_shove(enemy: Node2D, again: float) -> bool:
	var now := Engine.get_physics_frames()
	if now < _shoved.get(enemy.get_instance_id(), 0):
		return false
	_shoved[enemy.get_instance_id()] = now + int(again * Engine.physics_ticks_per_second)
	return true


func _sneeze(dish: String, rules: Dictionary, size: float, spot: Vector2, way: Vector2, amount: float) -> void:
	var radius: float = rules.radius + rules.radius_per_size * size
	Feel.sound("dash", 0.6)
	_show("puff", spot, Data.pixels(radius), SNEEZE)
	for enemy in _near(spot, radius):
		var away := spot.direction_to(enemy.global_position)
		if _can_shove(enemy, rules.shoves_again):
			_push(enemy, (away if away != Vector2.ZERO else way) * Data.pixels(rules.push))
		_hurt(dish, Hit.new(amount * rules.damage), enemy)


func _ring(dish: String, rules: Dictionary, amount_of_shots: float, spot: Vector2, victims: Array[Node2D], amount: float) -> void:
	for i in int(amount_of_shots):
		var direction := Vector2.from_angle(TAU * i / int(amount_of_shots))
		var hit := Hit.new(amount * rules.damage)
		hit.push = direction * 6.0
		var shot := _shot(dish, spot, direction, hit, rules.speed, rules.reach, victims)
		if shot == null:
			return
		shot.tint = RING_COLOR
		shot.radius = 4.5
		_attacks.add(shot)


## Enemies fall, and slide on the way they were going, or away from you.
func _butter(dish: String, rules: Dictionary, seconds: float, spot: Vector2, amount: float) -> void:
	var crash := func(enemy: Node2D) -> void:
		Feel.sound("heavy_hit", 1.2)
		_hurt(dish, Hit.new(amount * rules.damage), enemy)
	_patch(spot, seconds, Data.pixels(rules.radius), BUTTER, func(enemy: Node2D) -> void:
		if enemy.has_method("slide") and _can_shove(enemy, rules.shoves_again):
			var way: Vector2 = enemy.velocity.normalized()
			if way == Vector2.ZERO:
				way = player.global_position.direction_to(enemy.global_position)
			enemy.slide(way * Data.pixels(rules.speed), rules.seconds, crash)
			_hurt(dish, Hit.new(amount * rules.fall), enemy), rules.again)


## Whoever is tied already only stays tied for longer.
func _strings(dish: String, form: String, rules: Dictionary, most: float, spot: Vector2, victims: Array[Node2D]) -> void:
	var group := victims.slice(0, int(most))
	for enemy: Node2D in _attacks.by_distance(spot, _ids(victims), Data.pixels(rules.reach)):
		if group.size() < int(most):
			group.append(enemy)
	var strings: Strings = null
	for other: Strings in get_tree().get_nodes_in_group(Strings.STRINGS):
		if group.any(func(enemy: Node2D) -> bool: return enemy in other.tied):
			strings = other
			strings.renew(rules.seconds)
			break
	if strings == null and group.size() >= 2:
		strings = Strings.new()
		strings.setup(rules.seconds, rules.share, func(enemy: Node2D, amount: float) -> void: _hurt(dish, Hit.new(amount), enemy))
		_attacks.add(strings)
	if strings == null:
		return
	for enemy in group:
		if strings.tied.size() < int(most) and not _is_tied(enemy):
			strings.tie(enemy)
	if form == "claws" and run.cooking.has_mix(dish, "crab_melt"):
		for enemy in strings.tied:
			if is_instance_valid(enemy):
				_push(enemy, (spot - enemy.global_position) * run.cooking.recipe("crab_melt").pull)


func _is_tied(enemy: Node2D) -> bool:
	return get_tree().get_nodes_in_group(Strings.STRINGS).any(func(strings: Node) -> bool: return enemy in strings.tied)


func _stink(dish: String, form: String, rules: Dictionary, seconds: float, spot: Vector2, amount: float) -> void:
	if form == "puffballs" and run.cooking.has_mix(dish, "stink_garden") and _herd(dish, rules, spot, amount):
		return
	_patch(spot, seconds, Data.pixels(rules.radius), STINK, func(enemy: Node2D) -> void:
		if enemy.has_method("scare"):
			enemy.scare(spot, rules.scared), rules.again, "fog")


## Throws everyone around at the middle of the group, which hurts. Needs at least two.
func _herd(dish: String, rules: Dictionary, spot: Vector2, amount: float) -> bool:
	var group := _near(spot, rules.herd_radius)
	if group.size() < 2:
		return false
	var middle := Vector2.ZERO
	for enemy in group:
		middle += enemy.global_position / group.size()
	_show("puff", middle, Data.pixels(rules.radius), STINK_COLOR)
	for enemy in group:
		_push(enemy, (middle - enemy.global_position) * 0.9)
	later(Fighter.PUSH_SECONDS, func() -> void:
		Feel.sound("heavy_hit")
		for enemy: Variant in group:
			if is_instance_valid(enemy) and not enemy.vitals.is_dead():
				_hurt(dish, Hit.new(amount * rules.herd_damage), enemy))
	return true


func _dig(dish: String, rules: Dictionary, most: float, spot: Vector2, victims: Array[Node2D], amount: float) -> void:
	var others: Array[Node2D] = _attacks.by_distance(spot, _ids(victims), Data.pixels(rules.reach))
	for enemy in others.slice(0, int(most)):
		_trail(spot, enemy.global_position, 5.0, DIRT, rules.seconds)
		later(rules.seconds, func() -> void:
			if not is_instance_valid(enemy) or enemy.vitals.is_dead():
				return
			Feel.sound("explode", 1.5)
			_show("dirt", enemy.global_position, 26.0)
			var hit := Hit.new(amount * rules.damage)
			hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
			_hurt(dish, hit, enemy))


## The way it was heading, or else at the nearest other enemy.
func _roll(dish: String, rules: Dictionary, tiles: float, spot: Vector2, way: Vector2, victims: Array[Node2D], amount: float) -> void:
	if way == Vector2.ZERO:
		var next: Node2D = _attacks.nearest(spot, _ids(victims), Data.pixels(tiles * Data.UNITS_PER_TILE))
		way = spot.direction_to(next.global_position) if next != null else Vector2.from_angle(randf() * TAU)
	var hit := Hit.new(amount * rules.damage)
	hit.push = way * Data.pixels(rules.push)
	hit.weight = 0.2
	var shot := _shot(dish, spot, way, hit, rules.speed, tiles * Data.UNITS_PER_TILE, victims)
	if shot == null:
		return
	shot.pierces = true
	shot.radius = rules.radius
	shot.texture = Data.icon("tomato")
	_attacks.add(shot)
	shot.get_node("Sprite").scale = Vector2.ONE * 0.8
	shot.create_tween().set_loops().tween_property(shot.get_node("Sprite"), "rotation", TAU, 0.35).as_relative()


## Drags everyone near to the middle of it.
func _whirlpool(form: String, rules: Dictionary, seconds: float, spot: Vector2) -> void:
	_patch(spot, seconds, _size(rules, form), WHIRL, func(enemy: Node2D) -> void:
		if enemy.has_method("slide"):
			var speed := minf(Data.pixels(rules.speed), enemy.global_position.distance_to(spot) / 0.1)
			enemy.slide(enemy.global_position.direction_to(spot) * speed, 0.12, func(_enemy: Node2D) -> void: pass), 0.1, "whirl")


func _tipsy(dish: String, rules: Dictionary, seconds: float, spot: Vector2, victims: Array[Node2D], amount: float) -> void:
	_show("splash", spot, Data.pixels(rules.radius), WINE)
	var bump := func(enemy: Node2D) -> void:
		var hit := Hit.new(amount * rules.damage)
		hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
		_hurt(dish, hit, enemy)
	for enemy in _near(spot, rules.radius) + victims:
		if enemy.has_method("make_tipsy"):
			enemy.make_tipsy(seconds, rules, bump)


## Sticks one in everyone there. The third bursts, which hurts others around too.
func _spines(dish: String, rules: Dictionary, size: float, spot: Vector2, victims: Array[Node2D], amount: float) -> void:
	var there := _near(spot, rules.radius)
	for victim in victims:
		if victim not in there:
			there.append(victim)
	for enemy in there:
		if not is_instance_valid(enemy) or enemy.vitals.is_dead():
			continue  # an earlier burst got it
		var spines: Spines = null
		for node in enemy.get_children():
			if node is Spines and not node.is_queued_for_deletion():
				spines = node
		if spines == null:
			spines = Spines.new()
			enemy.add_child(spines)
		spines.add_one(rules.seconds)
		if spines.count < int(rules.needs):
			continue
		spines.queue_free()
		var centre := enemy.global_position
		var radius: float = rules.burst_radius + rules.radius_per_size * size
		Feel.sound("explode", 1.4)
		_show("spines", centre, Data.pixels(radius))
		for other in _near(centre, radius):
			var hit := Hit.new(amount * rules.damage)
			hit.push = centre.direction_to(other.global_position) * Data.pixels(rules.push)
			_hurt(dish, hit, other)


func _frost(dish: String, rules: Dictionary, times: float, spot: Vector2, victims: Array[Node2D]) -> void:
	_show("frost", spot, Data.pixels(rules.radius))
	var there := _near(spot, rules.radius)
	for victim in victims:
		if victim not in there:
			there.append(victim)
	for enemy in there:
		for i in int(times):
			_hurt(dish, Hit.new(0.0, ["chill"] as Array[String]), enemy)


func _doughballs(dish: String, rules: Dictionary, count: float, spot: Vector2, _victims: Array[Node2D], amount: float) -> void:
	var turn := randf() * TAU
	for i in int(count):
		if get_tree().get_nodes_in_group(Doughball.BALLS).size() >= int(Data.twists.most_doughballs):
			return
		var ball := Doughball.new()
		var way := Vector2.from_angle(turn + TAU * i / int(count))
		ball.setup(spot + way * 10.0, way, rules, func(enemy: Node2D, size: int, heading: Vector2) -> void:
			Feel.sound("hit", 0.9)
			var hit := Hit.new(amount * rules.damage * size)
			hit.push = heading * Data.pixels(rules.push) * sqrt(size)
			_hurt(dish, hit, enemy))
		_attacks.add(ball)


## The first one right there, the others around it.
func _cactus(dish: String, rules: Dictionary, count: float, spot: Vector2, amount: float) -> void:
	var turn := randf() * TAU
	for i in int(count):
		var where := spot
		if i > 0:
			where += Vector2.from_angle(turn + TAU * i / (int(count) - 1)) * Data.pixels(rules.apart)
		var patch := _patch(where, rules.seconds, Data.pixels(rules.radius), CACTUS, func(enemy: Node2D) -> void:
			var hit := Hit.new(amount * rules.damage)
			var away := where.direction_to(enemy.global_position)
			hit.push = (away if away != Vector2.ZERO else player.global_position.direction_to(where)) * Data.pixels(rules.push)
			_hurt(dish, hit, enemy), rules.again, "")
		var plant := Sprite2D.new()
		plant.texture = Data.icon("prickly_pear")
		plant.scale = Vector2.ONE * 1.1
		plant.position.y = -6.0
		patch.add_child(plant)


## Everyone there gets hurt again a while later, wherever they are by then.
func _sting(dish: String, rules: Dictionary, times: float, spot: Vector2, victims: Array[Node2D], amount: float) -> void:
	_show("sting", spot, Data.pixels(rules.radius))
	var there := _near(spot, rules.radius)
	for victim in victims:
		if victim not in there:
			there.append(victim)
	for enemy: Variant in there:
		later(rules.seconds, func() -> void:
			if is_instance_valid(enemy) and not enemy.vitals.is_dead():
				_show("sting", enemy.global_position, 24.0)
				_hurt(dish, Hit.new(amount * times), enemy))


## Goes the way it was heading, or else at the nearest other enemy.
func _twister(dish: String, rules: Dictionary, seconds: float, spot: Vector2, way: Vector2, victims: Array[Node2D], amount: float) -> void:
	if get_tree().get_nodes_in_group(Whirl.WHIRLS).size() >= int(rules.most):
		return
	if way == Vector2.ZERO:
		var next: Node2D = _attacks.nearest(spot, _ids(victims), Data.pixels(1000))
		way = spot.direction_to(next.global_position) if next != null else Vector2.from_angle(randf() * TAU)
	var whirl := Whirl.new()
	whirl.setup(spot, way.normalized(), Data.pixels(rules.speed), seconds, Data.pixels(rules.radius), rules.again, func(enemy: Node2D) -> void:
		_hurt(dish, Hit.new(amount * rules.damage), enemy))
	_attacks.add(whirl)


func _coil(dish: String, rules: Dictionary, size: float, spot: Vector2, amount: float) -> void:
	var radius: float = rules.radius + rules.radius_per_size * size
	var ring := ClosingRing.new()
	ring.setup(spot, Data.pixels(radius), rules.seconds, func() -> void:
		for enemy in _near(spot, radius):
			_push(enemy, (spot - enemy.global_position) * rules.pull)
			_hurt(dish, Hit.new(amount * rules.damage, ["fire"] as Array[String]), enemy))
	_attacks.add(ring)


## The same spot seen from the other side of you. Right next to you there is no other side.
func _mirror(dish: String, rules: Dictionary, size: float, spot: Vector2, amount: float) -> void:
	var where := player.global_position * 2.0 - spot
	if where.distance_to(player.global_position) < Data.pixels(rules.too_close):
		where = spot
	var radius: float = rules.radius + rules.radius_per_size * size
	_show("ginger", where, Data.pixels(radius))
	for enemy in _near(where, radius):
		var hit := Hit.new(amount * rules.damage)
		hit.push = where.direction_to(enemy.global_position) * Data.pixels(rules.push)
		_hurt(dish, hit, enemy)


## Only during a fight, or walking around would heal you for free.
func _frosting(dish: String, rules: Dictionary, heals: float, spot: Vector2) -> void:
	var group := "treats/" + dish
	if get_tree().get_nodes_in_group("enemies").is_empty() or not get_tree().get_nodes_in_group(group).is_empty():
		return
	var treat := Treat.new()
	treat.setup(spot, player, heals, rules.seconds, rules.again)
	treat.add_to_group(group)
	_attacks.add(treat)


func _dust(dish: String, rules: Dictionary, size: float, spot: Vector2, amount: float) -> void:
	var patch := _patch(spot, rules.seconds, Data.pixels(rules.radius + rules.radius_per_size * size), FLOUR, Callable(), INF, "powder")
	patch.add_to_group(DUST)
	patch.set_meta("dust", {"dish": dish, "amount": amount * rules.damage, "push": Data.pixels(rules.push), "settles": rules.settles})


## An attack landed here, which sets off flour that has settled. Never sets off other flour.
func blow_up_dust(spot: Vector2) -> void:
	for patch: Patch in get_tree().get_nodes_in_group(DUST):
		var dust: Dictionary = patch.get_meta("dust")
		if patch.is_queued_for_deletion() or patch._time < dust.settles or patch.global_position.distance_to(spot) > patch.radius:
			continue
		patch.queue_free()
		patch.remove_from_group(DUST)
		Feel.sound("explode", 1.2)
		var centre := patch.global_position
		_show("boom", centre, patch.radius, FLOUR_BLAST)
		_attacks.specials.exploded(centre, patch.radius)
		_show("puff", centre, patch.radius * 1.2, FLOUR_BLAST)
		for enemy: Node2D in _attacks.by_distance(centre, [] as Array[int], patch.radius):
			var hit := Hit.new(dust.amount)
			hit.push = centre.direction_to(enemy.global_position) * dust.push
			_hurt(dust.dish, hit, enemy)


## Bouillabaisse. Goes on the way the bounce was heading.
func _send_wave(dish: String, spot: Vector2, way: Vector2, amount: float) -> void:
	var rules: Dictionary = run.cooking.recipe("bouillabaisse")
	if way == Vector2.ZERO or get_tree().get_nodes_in_group(Wave.WAVES).size() >= int(rules.most):
		return
	var wave := Wave.new()
	wave.setup(spot, way.normalized(), Data.pixels(rules.speed), rules.reach / rules.speed, Data.pixels(rules.half_width), func(enemy: Node2D) -> void:
		_hurt(dish, Hit.new(amount * rules.damage), enemy))
	_attacks.add(wave)


## Carbonara. Noodles pull everyone near to the middle.
func _gather(spot: Vector2) -> void:
	var rules: Dictionary = run.cooking.recipe("carbonara")
	for enemy in _near(spot, rules.radius):
		if _can_shove(enemy, rules.again):
			var noodles := Noodles.new()
			noodles.setup(spot, enemy)
			_attacks.add(noodles)
			_push(enemy, (spot - enemy.global_position) * rules.pull)


## Crème Brûlée. The sugar around you took a hit.
func shatter() -> void:
	var rules: Dictionary = run.cooking.recipe("creme_brulee")
	var spot := player.global_position
	Feel.sound("explode", 1.7)
	_show("puff", spot, Data.pixels(rules.radius), SUGAR)
	_show("spines", spot, Data.pixels(rules.radius), SUGAR)
	for enemy in _near(spot, rules.radius):
		var hit := Hit.new(run.stat("attack_damage") * rules.damage)
		hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
		hit.weight = HEAVY
		_hurt("dessert", hit, enemy)


# What the flavors above are made of.


## A hit by a flavor, which is no moment by itself. It can still finish off someone who then bursts.
func _hurt(dish: String, hit: Hit, enemy: Node2D) -> void:
	if enemy.vitals.is_dead() or enemy.is_queued_for_deletion():
		return
	if dish in ATTACKS and hit.damage > 0.0:
		_attacks.mark(dish, enemy)
	player.deal(hit, enemy)


func _push(enemy: Node2D, way: Vector2) -> void:
	var hit := Hit.new()
	hit.push = way
	hit.weight = HEAVY
	player.deal(hit, enemy)


## A small shot that ignores whoever is there already. Null if there are too many. Still has to be added.
func _shot(dish: String, spot: Vector2, direction: Vector2, hit: Hit, speed: float, reach: float, victims: Array[Node2D], also: Callable = Callable()) -> Shot:
	if get_tree().get_nodes_in_group(SHOTS).size() >= int(Data.twists.most_shots):
		return null
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(player, direction, hit, speed, reach, Fighter.ENEMY_LAYER)
	shot.on_hit = func(enemy: Node2D) -> void:
		_hurt(dish, hit, enemy)
		if also.is_valid():
			also.call(enemy)
	var rids: Array[RID] = []
	for victim in victims:
		rids.append(victim.get_rid())
	shot.ignore = rids
	shot.position = spot
	shot.add_to_group(SHOTS)
	return shot


## Steps leave smaller ones, since there are so many.
func _size(rules: Dictionary, form: String) -> float:
	return Data.pixels(rules.radius) * (0.65 if form == "steps" else 1.0)


## The oldest one goes if there are too many.
func _patch(spot: Vector2, seconds: float, radius: float, color: Color, touch: Callable = Callable(), again: float = INF, look: String = "puddle") -> Patch:
	var there := get_tree().get_nodes_in_group(Patch.PATCHES)
	if there.size() >= int(Data.twists.most_patches):
		there[0].queue_free()
		there[0].remove_from_group(Patch.PATCHES)
	var patch := Patch.new()
	patch.setup(spot, seconds, radius, color, touch)
	patch.again = again
	patch.look = look
	_attacks.add(patch)
	return patch


## Patches in a line, up to the first wall.
func _trail(from: Vector2, to: Vector2, radius: float, color: Color, seconds: float, touch: Callable = Callable(), again: float = INF) -> void:
	if touch.is_valid():
		var wall := player.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, Fighter.WORLD_LAYER))
		to = wall.position if not wall.is_empty() else to
	var count := ceili(from.distance_to(to) / TRAIL_STEP) + 1
	for i in count:
		_patch(from.move_toward(to, i * TRAIL_STEP), seconds, radius, color, touch, again)


## A picture that plays once there, as big as what it reaches.
func _show(id: String, spot: Vector2, radius: float, paint: Color = Color.WHITE) -> void:
	if not Feel.on:
		return
	var picture := Effect.new()
	picture.setup(id, spot, paint, 0.0, radius / Data.effects[id].reach)
	_attacks.add(picture)


## Everyone alive around a spot, with radius in hundredths of a tile.
func _near(spot: Vector2, radius: float) -> Array[Node2D]:
	return _attacks.by_distance(spot, [] as Array[int], Data.pixels(radius))


func _ids(enemies: Array[Node2D]) -> Array[int]:
	var ids: Array[int] = []
	for enemy in enemies:
		ids.append(enemy.get_instance_id())
	return ids


## Won't happen if the player has left the room by then.
func later(seconds: float, what: Callable, group: String = "") -> void:
	var clock := Node2D.new()
	clock.add_to_group("shots")
	if group != "":
		clock.add_to_group(group)
	_attacks.add(clock)
	var tween := clock.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_callback(func() -> void:
		clock.queue_free()
		what.call()).set_delay(seconds)
