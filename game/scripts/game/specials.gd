extends Node
## What the recipes of the Garden, the Caravan, the Bakery and the Pressed Pages do. The player, attacks.gd and the room
## tell it when something happens, and it looks at what is in the meal. Numbers are in `recipes` in
## twists.json. The older recipes happen where their forms and flavors do, in flavors.gd and attacks.gd.
## What a recipe does by itself hurts through flavors._hurt, so nothing goes on forever.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const Patch := preload("res://scripts/game/patch.gd")
const Strings := preload("res://scripts/game/strings.gd")
const Tag := preload("res://scripts/game/tag.gd")
const DateBomb := preload("res://scripts/game/date_bomb.gd")
const Spikes := preload("res://scripts/game/spikes.gd")
const Decoy := preload("res://scripts/game/decoy.gd")
const Second := preload("res://scripts/game/second.gd")
const Heap := preload("res://scripts/game/heap.gd")
const TonicPlant := preload("res://scripts/game/tonic_plant.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Flame := preload("res://scripts/game/flame.gd")
const Omen := preload("res://scripts/game/omen.gd")
const Bolt := preload("res://scripts/game/bolt.gd")
const ENEMIES := "enemies"
const GLAZE := Color(1.6, 0.85, 0.2, 0.95)
const HEAT := Color(2.0, 0.55, 0.12, 0.95)
const BLAST := Color(1.0, 0.75, 0.35)
const PEA := Color(0.62, 0.82, 0.4, 0.85)
const MINT := Color(0.6, 1.45, 1.05)
const COCOA := Color(0.45, 0.24, 0.14)
const JAM := Color(0.95, 0.2, 0.3)
const STOPPED := Color(0.62, 0.7, 1.1)
const SMOKE := Color(0.8, 0.75, 0.75)
const FOAM := Color(1.0, 0.97, 0.9)
const VEGETABLES: Array[Color] = [Color(0.95, 0.3, 0.2), Color(0.75, 0.4, 0.75), Color(0.95, 0.92, 0.85)]

var soaked := 0.0  # what hurt you just now, from Bread Pudding
var _player: Fighter
var _run: RunState
var _attacks: Node
var _last: Array[Dictionary] = []  # {victim, damage} of the last hits, for Ratatouille
var _soup := 0  # hits since the last fog
var _fog: Patch
var _heats: Array[Patch] = []
var _melting: Dictionary[int, Dictionary] = {}  # enemy's id -> {enemy, left}
var _waiting: Dictionary[int, Dictionary] = {}  # enemy's id -> {more} while Mole is on its way
var _moled: Dictionary[int, int] = {}  # enemy's id -> the frame from which it can again
var _soak_left := 0.0
var _still := 0.0
var _walking := 0.0
var _paused := 0.0
var _way_done := 0.0  # pixels walked since the last gingerbread
var _decoy_wait := 0.0
var _honeyed: Variant  # the last one you dashed through, who may be gone by now
var _slices := 0
var _dash_from := Vector2.ZERO
var _tea_left := 0.0
var _tick := false  # every other frame, while there's tea
var _slowed: Array[Node] = []
var _second_cup := false
var _stop_left := 0.0  # while time stands still
var _kept := {}  # enemy's id -> {"damage", "effects", "push"} until it goes on
var _rng := RandomNumberGenerator.new()


## Call before adding it to the tree.
func setup(attacks: Node, who: Fighter, state: RunState) -> void:
	_attacks = attacks
	_player = who
	_run = state
	_rng.randomize()


## Whether this recipe is in the meal, in its own dish.
func has(id: String) -> bool:
	return _run.cooking.has_mix(_rules(id).dish, id)


func _rules(id: String) -> Dictionary:
	return _run.cooking.recipe(id)


## At half strength some only work every other room.
func _is_turn(id: String) -> bool:
	return _run.cooking.rooms % int(_rules(id).get("every", 1)) == 0


## A new room, or a new meal.
func start() -> void:
	_last.clear()
	_soup = 0
	_heats.clear()
	_melting.clear()
	_waiting.clear()
	_moled.clear()
	soaked = 0.0
	_still = 0.0
	_walking = 0.0
	_way_done = 0.0
	_decoy_wait = 0.0
	_honeyed = null
	_slices = 0
	_second_cup = false
	_run.rooted = 1.0
	_kept.clear()
	_stop_left = 0.0
	_end_tea()


func _exit_tree() -> void:
	_run.rooted = 1.0
	_end_tea()


## Once per frame, with how far you got in it.
func tick(delta: float, way: Vector2) -> void:
	var moved := way.length() > 0.2
	_still = 0.0 if moved else _still + delta
	_paused = 0.0 if moved else _paused + delta
	_soak_left = maxf(_soak_left - delta, 0.0)
	if _soak_left <= 0.0:
		soaked = 0.0
	if has("spiced_nuts"):
		_walking = _walking + delta if moved else (_walking if _paused <= _rules("spiced_nuts").rest else 0.0)
	else:
		_walking = 0.0
	_take_root()
	_hide_in_fog()
	_press_together(delta)
	_leave_gingerbread(delta, way)
	if _tea_left > 0.0:
		_steep(delta)
	if _stop_left > 0.0:
		_stand_still(delta)
	_bring_second()
	_watch_for_smoke()


# Every hit of a weapon.

## A weapon is about to hit. Returns the hit it becomes.
func sharpen(dish: String, hit: Hit, victim: Node2D) -> Hit:
	if hit.damage <= 0.0:
		return hit
	var share := walked_share()
	if share > 0.2:
		hit = hit.stronger(1.0 + share * _rules("spiced_nuts").most)
		_walking = 0.0
	if soaked > 0.0 and not hit.plain and _run.cooking.has_mix(dish, "bread_pudding"):
		var more: Hit = hit.stronger(1.0)
		more.damage += soaked * _rules("bread_pudding").times
		soaked = 0.0
		_attacks.flavors._show("splash", victim.global_position, 40.0, BLAST)
		return more
	return hit


## Mole keeps the first hit on someone for later. Returns what lands right now.
func hold_back(dish: String, hit: Hit, victim: Node2D) -> Hit:
	if hit.plain or hit.damage <= 0.0 or not _run.cooking.has_mix(dish, "mole"):
		return hit
	var id := victim.get_instance_id()
	if _waiting.has(id):
		_waiting[id].more += hit.damage
		return hit
	if Engine.get_physics_frames() < _moled.get(id, 0):
		return hit
	var rules := _rules("mole")
	_waiting[id] = {"more": 0.0}
	Tag.on(victim, "mole").lasts(rules.seconds)
	_attacks.flavors.later(rules.seconds, func() -> void:
		var since: Dictionary = _waiting.get(id, {"more": 0.0})
		_waiting.erase(id)
		_moled[id] = Engine.get_physics_frames() + int(rules.again * Engine.physics_ticks_per_second)
		var who: Variant = instance_from_id(id)
		if not _is_there(who):
			return
		Feel.sound("heavy_hit", 0.8)
		_attacks.flavors._show("splash", who.global_position, 44.0, COCOA)
		var late := Hit.new(hit.damage * rules.times + since.more * rules.share, hit.effects, hit.lasting)
		late.crit = true
		_attacks.flavors._hurt(dish, late, who))
	return hit.blocked()


## A weapon has hit someone, who may be dead by now.
func landed(dish: String, hit: Hit, victim: Node2D, spot: Vector2) -> void:
	if hit.plain:
		return
	var cooking := _run.cooking
	if cooking.has_mix(dish, "ratatouille"):
		_repeat_last(dish, hit.damage, victim, spot)
	if cooking.has_mix(dish, "pea_soup"):
		_soup += 1
		if _soup >= int(_rules("pea_soup").hits):
			_soup = 0
			_cook_fog()
	if cooking.has_mix(dish, "curry"):
		_heat_up(dish, hit.damage, spot)
	if cooking.has_mix(dish, "stuffed_dates") and _is_there(victim):
		_hand_bomb(dish, hit.damage, victim)
	if cooking.has_mix(dish, "croque_madame") and _can_melt(victim):
		_melting[victim.get_instance_id()] = {"enemy": victim, "left": _rules("croque_madame").seconds}
		Tag.on(victim, "cheese").lasts(_rules("croque_madame").seconds)


## Whatever finishes this enemy off, it counts for these recipes.
func mark(dish: String, victim: Node2D) -> void:
	if _run.cooking.has_mix(dish, "roast_carrots") and not victim.has_meta("roast_carrots"):
		victim.set_meta("roast_carrots", true)
		victim.died.connect(_glaze.bind(dish, victim))


func _is_there(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and not enemy.vitals.is_dead()


func _repeat_last(dish: String, damage: float, victim: Node2D, spot: Vector2) -> void:
	var rules := _rules("ratatouille")
	if _last.size() < int(rules.hits) - 1:
		_last.append({"victim": victim, "damage": damage})
		return
	var again := _last.duplicate()
	_last.clear()
	Feel.sound("heavy_hit", 1.2)
	for i in again.size():
		var who: Variant = again[i].victim
		if not _is_there(who):
			who = victim if _is_there(victim) else _attacks.nearest(spot, [] as Array[int], Data.pixels(600))
		if not _is_there(who):
			return
		_attacks.flavors._show("splash", who.global_position + Vector2.from_angle(TAU * i / 3.0) * 12.0, 30.0, VEGETABLES[i % 3])
		_attacks.flavors._hurt(dish, Hit.new(again[i].damage * rules.share), who)


func _glaze(dish: String, victim: Node2D) -> void:
	if not _run.cooking.has_mix(dish, "roast_carrots"):
		return
	var rules := _rules("roast_carrots")
	var damage: float = _run.stat("attack_damage") * rules.damage
	var flavors: Node = _attacks.flavors
	var crash := func(enemy: Node2D) -> void:
		Feel.crashed()
		flavors._hurt(dish, Hit.new(damage), enemy)
	flavors._patch(victim.global_position, rules.seconds, Data.pixels(rules.radius), GLAZE, func(enemy: Node2D) -> void:
		if enemy.has_method("slide") and flavors._can_shove(enemy, rules.again):
			var way: Vector2 = enemy.velocity.normalized()
			if way == Vector2.ZERO:
				way = _player.global_position.direction_to(enemy.global_position)
			enemy.slide(way * Data.pixels(rules.speed), rules.slides, crash), 0.2)


func _cook_fog() -> void:
	var rules := _rules("pea_soup")
	if is_instance_valid(_fog):
		_fog.fade()
	Feel.sound("dash", 0.5)
	_fog = _attacks.flavors._patch(_player.global_position, rules.seconds, Data.pixels(rules.radius), PEA, Callable(), INF, "fog")


## In the fog nobody sees you, and whoever is in it sees nothing at all.
func _hide_in_fog() -> void:
	if not is_instance_valid(_fog) or _fog._left <= Patch.FADE_SECONDS:
		return
	var hidden := _fog.global_position.distance_to(_player.global_position) <= _fog.radius
	for enemy: Node2D in get_tree().get_nodes_in_group(ENEMIES):
		if hidden or _fog.global_position.distance_to(enemy.global_position) <= _fog.radius:
			enemy.lose_sight(_rules("pea_soup").lasts)


## Either every heat near it erupts, or there's a new one.
func _heat_up(dish: String, damage: float, spot: Vector2) -> void:
	var rules := _rules("curry")
	_heats.assign(_heats.filter(func(heat: Variant) -> bool: return is_instance_valid(heat) and not heat.is_queued_for_deletion() and heat._left > Patch.FADE_SECONDS))
	var near := _heats.filter(func(heat: Patch) -> bool: return heat.global_position.distance_to(spot) <= Data.pixels(rules.near))
	if near.is_empty():
		if _heats.size() >= int(rules.most):
			_heats.pop_front().fade()
		_heats.append(_attacks.flavors._patch(spot, rules.seconds, Data.pixels(rules.radius) * 0.75, HEAT))
		return
	for heat: Patch in near:
		if heat._time < rules.settles:
			continue
		_heats.erase(heat)
		heat.fade()
		var centre := heat.global_position
		Feel.sound("explode", 1.2)
		_attacks.flavors._show("boom", centre, Data.pixels(rules.radius), BLAST)
		exploded(centre, Data.pixels(rules.radius))
		for enemy: Node2D in _attacks.by_distance(centre, [] as Array[int], Data.pixels(rules.radius)):
			var hit := Hit.new(damage * rules.damage, ["fire"] as Array[String])
			hit.push = centre.direction_to(enemy.global_position) * Data.pixels(rules.push)
			_attacks.flavors._hurt(dish, hit, enemy)


func _hand_bomb(dish: String, damage: float, victim: Node2D) -> void:
	var rules := _rules("stuffed_dates")
	if get_tree().get_nodes_in_group(DateBomb.BOMBS).size() >= int(rules.most):
		return
	var others := func() -> Array: return get_tree().get_nodes_in_group(ENEMIES).filter(func(enemy: Node2D) -> bool:
		return enemy.collision_layer & Fighter.ENEMY_LAYER and _is_there(enemy))
	var bomb := DateBomb.new()
	bomb.setup(victim, rules.seconds, Data.pixels(rules.touch), rules.again, others, func(spot: Vector2, passes: int) -> void:
		var radius: float = rules.radius + rules.radius_per_pass * passes
		Feel.sound("explode")
		_attacks.flavors._show("boom", spot, Data.pixels(radius))
		exploded(spot, Data.pixels(radius))
		for enemy: Node2D in _attacks.by_distance(spot, [] as Array[int], Data.pixels(radius)):
			var hit := Hit.new(damage * (rules.damage + rules.damage_per_pass * passes))
			hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
			hit.weight = 0.5
			_attacks.flavors._hurt(dish, hit, enemy))
	_attacks.add(bomb)


## Only enemies that a room can start with. Pieces and helpers belong to someone.
func _can_melt(enemy: Variant) -> bool:
	return _is_there(enemy) and enemy._stats.has("weight") and enemy.collision_layer & Fighter.ENEMY_LAYER != 0 and enemy.get("other") == null


func _press_together(delta: float) -> void:
	for id: int in _melting.keys():
		if not _melting.has(id):
			continue  # it was just pressed into another one
		var one := _melting[id]
		one.left -= delta
		if one.left <= 0.0 or not _can_melt(one.enemy):
			_melting.erase(id)
			continue
		var enemy: Node2D = one.enemy
		if enemy.get_meta("pressed", 0) >= int(_rules("croque_madame").most):
			continue
		for other: Node2D in get_tree().get_nodes_in_group(ENEMIES):
			if other != enemy and _can_melt(other) and other.global_position.distance_to(enemy.global_position) <= Data.pixels(_rules("croque_madame").touch):
				_press(enemy, other)
				break


## The other one leaves what it always leaves, but nothing else happens. So no yolk crawls out.
func _press(enemy: Node2D, other: Node2D) -> void:
	var rules := _rules("croque_madame")
	Feel.sound("heavy_hit", 0.7)
	_attacks.flavors._show("puff", enemy.global_position, 40.0, BLAST)
	var more: float = other.vitals.health * rules.keeps
	enemy.vitals.max_health += more
	enemy.vitals.health += more
	enemy.set_meta("pressed", enemy.get_meta("pressed", 0) + other.get_meta("pressed", 0) + 1)
	enemy.swell(rules.bigger)
	Tag.on(enemy, "toast")
	_melting.erase(enemy.get_instance_id())
	_melting.erase(other.get_instance_id())
	other.vitals.health = 0.0
	other.died.emit()


# Walking and standing.

## How far Spiced Nuts are, from 0 to 1.
func walked_share() -> float:
	return clampf(_walking / _rules("spiced_nuts").seconds, 0.0, 1.0)


func _take_root() -> void:
	var rules := _rules("tomato_salad")
	var before := _run.rooted
	_run.rooted = rules.reach if has("tomato_salad") and _still >= rules.seconds else 1.0
	if _run.rooted > before:
		Feel.sound("block", 0.6)
		_attacks.flavors._show("puff", _player.global_position, 30.0, PEA)


func _leave_gingerbread(delta: float, way: Vector2) -> void:
	_decoy_wait = maxf(_decoy_wait - delta, 0.0)
	if not has("gingerbread") or get_tree().get_nodes_in_group(ENEMIES).is_empty():
		_way_done = 0.0
		return
	var rules := _rules("gingerbread")
	_way_done += way.length()
	if _way_done < rules.tiles * Data.TILE_PIXELS or _decoy_wait > 0.0 or not get_tree().get_nodes_in_group(Decoy.DECOYS).is_empty():
		return
	_way_done = 0.0
	_decoy_wait = rules.seconds + rules.again
	var decoy := Decoy.new()
	decoy.setup(_player, rules.seconds, int(rules.bites), Data.pixels(rules.reach))
	_attacks.add(decoy)


## Someone got through to you.
func hurt(amount: float) -> void:
	if has("bread_pudding"):
		soaked += amount
		_soak_left = _rules("bread_pudding").seconds


# Dashing.

## A dash starts. Returns how much longer than usual it is.
func dashed() -> float:
	_dash_from = _player.global_position
	return _rules("meringue").longer if has("meringue") else 1.0


## Once for everyone it goes through.
func touched(enemy: Node2D) -> void:
	if has("honey_cake"):
		_tie(enemy)
	if has("strawberry_tart"):
		_slice(enemy)


func _tie(enemy: Node2D) -> void:
	var rules := _rules("honey_cake")
	var before: Variant = _honeyed
	_honeyed = enemy
	Tag.on(enemy, "honey").lasts(rules.seconds)
	if not _is_there(before) or before == enemy:
		return
	var tied: Strings = null
	for strings: Strings in get_tree().get_nodes_in_group(Strings.STRINGS):
		if enemy in strings.tied:
			strings.renew(rules.seconds)
			return
		if before in strings.tied:
			tied = strings
	if tied == null:
		tied = Strings.new()
		tied.setup(rules.seconds, rules.share, func(other: Node2D, amount: float) -> void: _attacks.flavors._hurt("dessert", Hit.new(amount), other))
		_attacks.add(tied)
		tied.tie(before)
	tied.renew(rules.seconds)
	tied.tie(enemy)


func _slice(enemy: Node2D) -> void:
	var rules := _rules("strawberry_tart")
	_slices += 1
	Tag.on(enemy, "slice").count += 1
	Feel.sound("hit", 1.3)
	if _slices < int(rules.slices):
		return
	_slices = 0
	Feel.sound("explode", 1.2)
	for other: Node2D in get_tree().get_nodes_in_group(ENEMIES):
		var plate := Tag.of(other, "slice")
		if plate == null or not _is_there(other):
			continue
		plate.queue_free()
		_attacks.flavors._show("splash", other.global_position, 34.0, JAM)
		var hit := Hit.new(_run.stat("attack_damage") * rules.damage * plate.count)
		hit.crit = true
		_attacks.flavors._hurt("dessert", hit, other)


func dash_ended() -> void:
	if has("meringue"):
		var rules := _rules("meringue")
		var spot := _player.global_position
		_attacks.flavors._show("puff", spot, Data.pixels(rules.radius), FOAM)
		for enemy: Node2D in _attacks.by_distance(spot, [] as Array[int], Data.pixels(rules.radius)):
			var hit := Hit.new(_run.stat("attack_damage") * rules.damage)
			hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
			hit.weight = 0.7
			_attacks.flavors._hurt("dessert", hit, enemy)
	if has("prickly_pear_sorbet") and _dash_from.distance_to(_player.global_position) > Data.TILE_PIXELS:
		_leave_spikes()


func _leave_spikes() -> void:
	var rules := _rules("prickly_pear_sorbet")
	var there := get_tree().get_nodes_in_group(Spikes.ROWS)
	if there.size() >= int(rules.most):
		there[0].melt()
		there[0].remove_from_group(Spikes.ROWS)
	var spikes := Spikes.new()
	spikes.setup(_dash_from, _player.global_position, rules.seconds, Data.pixels(rules.touch), rules.again, func(enemy: Node2D) -> void:
		_attacks.flavors._hurt("dessert", Hit.new(_run.stat("attack_damage") * rules.damage, ["chill"] as Array[String]), enemy))
	spikes.add_to_group(Spikes.ROWS)
	_attacks.add(spikes)


# The potion.

## Whether a potion does something even if you're fine.
func wants_potion() -> bool:
	return has("garden_tonic") or ((has("mint_tea") or has("affogato")) and not get_tree().get_nodes_in_group(ENEMIES).is_empty())


## `again` is the second cup of a Hot Chocolate.
func drank(again: bool = false) -> void:
	if has("garden_tonic"):
		var rules := _rules("garden_tonic")
		var plant := TonicPlant.new()
		plant.setup(_player.global_position, _player, rules)
		_attacks.add(plant)
	if has("mint_tea") and not get_tree().get_nodes_in_group(ENEMIES).is_empty():
		_tea_left = _rules("mint_tea").seconds
		_attacks.flavors._show("puff", _player.global_position, 90.0, MINT)
	if has("affogato") and not get_tree().get_nodes_in_group(ENEMIES).is_empty():
		_stop_left = _rules("affogato").seconds
		Feel.sound("block", 0.4)
		_attacks.flavors._show("puff", _player.global_position, 160.0, STOPPED)
	if has("hot_chocolate") and not again:
		_second_cup = not get_tree().get_nodes_in_group(ENEMIES).is_empty()


## There is one more sip for when the room is cleared.
func has_second_cup() -> bool:
	return _second_cup


func room_cleared() -> void:
	if has("foragers_plate") and _is_turn("foragers_plate") and _player.room != null:
		var found := _run.cooking.forage(_rng)
		if not found.is_empty():
			_player.room.offer_forage(found)
	if _second_cup:
		_second_cup = false
		if has("hot_chocolate") and _is_turn("hot_chocolate"):
			_player.sip()


## Enemies and what they threw only move every other frame.
func _steep(delta: float) -> void:
	_tea_left -= delta
	if _tea_left <= 0.0:
		_end_tea()
		return
	_tick = not _tick
	_hold_back_time(_tick, MINT)


func _stand_still(delta: float) -> void:
	_stop_left -= delta
	if _stop_left > 0.0:
		_hold_back_time(false, STOPPED)
		return
	_end_tea()
	var kept := _kept
	_kept = {}
	if kept.is_empty():
		return
	Feel.sound("heavy_hit", 0.6)
	for id: int in kept:
		var who: Variant = instance_from_id(id)
		if not _is_there(who):
			continue
		var effects: Array[String] = []
		effects.assign(kept[id].effects)
		var hit := Hit.new(kept[id].damage, effects)
		hit.push = kept[id].push
		hit.crit = true
		_attacks.flavors._show("splash", who.global_position, 40.0, STOPPED)
		_player.deal(hit, who)


## While time stands still nobody feels anything yet. Returns whether it kept the hit.
func keep_for_later(hit: Hit, victim: Node2D) -> bool:
	if _stop_left <= 0.0 or not victim.is_in_group(ENEMIES):
		return false
	var all: Dictionary = _kept.get_or_add(victim.get_instance_id(), {"damage": 0.0, "effects": [], "push": Vector2.ZERO})
	all.damage += hit.damage
	for effect in hit.effects:
		if effect not in all.effects:
			all.effects.append(effect)
	if hit.push.length() > all.push.length():
		all.push = hit.push
	Tag.on(victim, "mole").lasts(_stop_left)
	Feel.sound("hit", 0.6)
	return true


func _hold_back_time(moves: bool, paint: Color) -> void:
	for node in get_tree().get_nodes_in_group(ENEMIES) + get_tree().get_nodes_in_group("shots").filter(_is_theirs):
		if node not in _slowed:
			_slowed.append(node)
			if node.is_in_group(ENEMIES):
				node.sprite.self_modulate = paint
		node.set_physics_process(moves)


func _is_theirs(node: Node) -> bool:
	return node is Flame or node is Omen or node is Bolt or (node is Shot and node.is_at_player()) or node.get("prey") != null


func _end_tea() -> void:
	_tea_left = 0.0
	for node: Variant in _slowed:
		if is_instance_valid(node):
			node.set_physics_process(true)
			if node.is_in_group(ENEMIES):
				node.sprite.self_modulate = Color.WHITE
	_slowed.clear()


# A second you, and what smolders.

func _bring_second() -> void:
	var there := get_tree().get_nodes_in_group(Second.SECONDS_OF_YOU)
	if not has("sunday_roast"):
		for one in there:
			one.queue_free()
	elif there.is_empty():
		var second := Second.new()
		second.follow(_attacks, _player, _rules("sunday_roast"))
		_attacks.add(second)


func _watch_for_smoke() -> void:
	if not has("smokehouse"):
		return
	for enemy in get_tree().get_nodes_in_group(ENEMIES):
		if not enemy.has_meta("smokehouse"):
			enemy.set_meta("smokehouse", true)
			enemy.died.connect(_smolder.bind(enemy))


func _smolder(enemy: Node2D) -> void:
	if not has("smokehouse"):
		return
	var there := get_tree().get_nodes_in_group(Heap.HEAPS)
	if there.size() >= int(_rules("smokehouse").most):
		there[0].queue_free()
		there[0].remove_from_group(Heap.HEAPS)
	var heap := Heap.new()
	heap.setup(enemy.global_position, _player, Data.pixels(_rules("smokehouse").touch), _light_heaps)
	heap.add_to_group(Heap.HEAPS)
	_attacks.add(heap)


## Something of yours or of the room blew up here.
func exploded(spot: Vector2, radius: float) -> void:
	if get_tree().get_nodes_in_group(Heap.HEAPS).any(func(heap: Node2D) -> bool: return heap.global_position.distance_to(spot) <= radius + 12.0):
		_light_heaps()


## All of them, one after the other, the nearest first. What dies by it smolders again.
func _light_heaps() -> void:
	var rules := _rules("smokehouse")
	var heaps := get_tree().get_nodes_in_group(Heap.HEAPS)
	var from := _player.global_position
	heaps.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for i in heaps.size():
		var heap: Node2D = heaps[i]
		heap.remove_from_group(Heap.HEAPS)
		heap.set_physics_process(false)
		var there: WeakRef = weakref(heap)
		var spot := heap.global_position
		_attacks.flavors.later(0.01 + i * rules.apart, func() -> void:
			if there.get_ref() == null or there.get_ref().is_queued_for_deletion():
				return
			there.get_ref().queue_free()
			Feel.sound("explode", 1.0 + 0.05 * i)
			_attacks.flavors._show("boom", spot, Data.pixels(rules.radius))
			_attacks.flavors._show("puff", spot, Data.pixels(rules.radius) * 1.2, SMOKE)
			for enemy: Node2D in _attacks.by_distance(spot, [] as Array[int], Data.pixels(rules.radius)):
				var hit := Hit.new(_run.weapon_damage("appetizer") * rules.damage)
				hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
				hit.weight = 0.5
				_attacks.flavors._hurt("appetizer", hit, enemy))


# What the player shows as marks around their feet: [done, all of them], or [].

func hits() -> Array[int]:
	var marks: Array[int] = []
	if has("ratatouille"):
		marks.assign([_last.size(), int(_rules("ratatouille").hits)])
	elif has("pea_soup"):
		marks.assign([_soup, int(_rules("pea_soup").hits)])
	return marks


func steps() -> Array[int]:
	var marks: Array[int] = []
	if has("spiced_nuts"):
		var all := int(_rules("spiced_nuts").marks)
		marks.assign([int(walked_share() * all), all])
	return marks
