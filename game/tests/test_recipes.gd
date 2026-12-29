extends "res://tests/scene_test.gd"
## The recipes with exact ingredients, and the recipe book. Torn pages are in test_guardians.gd.
## The recipes that come from a form and flavors are in test_twists.gd. Must print RECIPES OK.
## "-- --part=first", "garden", "caravan", "bakery", "pressed" or "book" does only that.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Wave := preload("res://scripts/game/wave.gd")
const HotPan := preload("res://scripts/game/hot_pan.gd")
const Ghost := preload("res://scripts/game/ghost.gd")
const StationLine := preload("res://scripts/game/station_line.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Pad := preload("res://scripts/game/pad.gd")
const Tag := preload("res://scripts/game/tag.gd")
const DateBomb := preload("res://scripts/game/date_bomb.gd")
const Spikes := preload("res://scripts/game/spikes.gd")
const Decoy := preload("res://scripts/game/decoy.gd")
const Second := preload("res://scripts/game/second.gd")
const Heap := preload("res://scripts/game/heap.gd")
const Forage := preload("res://scripts/game/forage.gd")
const TonicPlant := preload("res://scripts/game/tonic_plant.gd")
const BOUILLABAISSE := {"main_dish/protein/0": "clam:2", "main_dish/topping/0": "fish:1", "main_dish/spice/0": "garlic:1"}
const CARBONARA := {"main_dish/protein/0": "egg:1", "main_dish/carb/0": "flour:1", "main_dish/extra/0": "cheese:1"}
const SHAKSHUKA := {"appetizer/protein/0": "egg:1", "appetizer/topping/0": "tomato:1", "appetizer/spice/0": "paprika:1"}
const CREME_BRULEE := {"dessert/base/0": "egg:1", "dessert/sweetener/0": "sugar:1", "dessert/garnish/0": "chili:1"}
const TRAIL_MIX := {"side/base/0": "almond:1", "side/spice/0": "salt:1", "side/spice/1": "paprika:1"}
const HOT_TODDY := {"drink/liquid/0": "lemon:1", "drink/flavor/0": "ginger:1", "drink/enhancement/0": "honey:1"}

var save := ""


func _run() -> void:
	var part := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	save = "user://test_recipes%s.json" % part
	DirAccess.remove_absolute(save)
	await start_game(save)
	Feel.on = shots != ""
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	await frames(3)
	if part in ["", "first"]:
		await _test_bouillabaisse()
		await _test_carbonara()
		await _test_shakshuka()
		await _test_creme_brulee()
		await _test_trail_mix()
		await _test_hot_toddy()
	if part in ["", "garden"]:
		await _test_garden()
	if part in ["", "caravan"]:
		await _test_caravan()
	if part in ["", "bakery"]:
		await _test_bakery()
	if part in ["", "pressed"]:
		await _test_pressed()
	if part in ["", "book"]:
		await _test_book()
	DirAccess.remove_absolute(save)
	finish("RECIPES")


func ready(spot: Vector2, meal: Dictionary, recipe: String) -> void:
	await clear_enemy()
	main._clear_shots()
	main.run.cooking.clear_meal()
	main.run.cooking.known_mixes.clear()  # or it isn't news
	await eat(meal)
	check(main.run.cooking.has_mix(Data.twists.recipes[recipe].dish, recipe) and "New recipe: %s" % Data.twists.recipes[recipe].name in main.run.cooking.news()[0], "%s is cooked, and you're told (%s)" % [recipe, main.run.cooking.news()])
	main.player.global_position = spot
	main.player.vitals.heal(1000.0)
	await frames(75)


func dash(code: Key) -> void:
	key(code, true)
	await tap(KEY_SPACE)
	key(code, false)
	await frames(12)


func _test_bouillabaisse() -> void:
	await ready(at(-10, 5), BOUILLABAISSE, "bouillabaisse")
	var beside := still_enemy(at(0, 6))
	var away := still_enemy(at(0, 1))
	main.player.attacks.flavors._send_wave("main_dish", at(-2, 5), Vector2.RIGHT, 10.0)
	await frames(14)
	await shot("recipe_bouillabaisse")
	await frames(55)
	check(beside.global_position.x > at(2.5, 0).x and is_equal_approx(lost(beside), 4.0), "the wave takes along who it hits, once (%.1f, %s)" % [beside.global_position.x / TILE, lost(beside)])
	check(away.global_position.distance_to(at(0, 1)) < 2.0 and lost(away) == 0.0, "and nobody else")
	check(get_nodes_in_group(Wave.WAVES).is_empty(), "until it's gone")
	# From a real shot, off a real enemy.
	await ready(at(-6, 4), BOUILLABAISSE, "bouillabaisse")
	var first := still_enemy(at(-2, 4))
	still_enemy(at(1, 5))
	await aim_at(first)
	await click(MOUSE_BUTTON_LEFT)
	var most := 0
	for i in 40:
		await frames(1)
		most = maxi(most, get_nodes_in_group(Wave.WAVES).size())
	check(most >= 1 and most <= 4, "each bounce sends one (%d)" % most)


func _test_carbonara() -> void:
	await ready(at(-10, 5), CARBONARA, "carbonara")
	var around := [still_enemy(at(-3, 4)), still_enemy(at(3, 4)), still_enemy(at(0, 6.5))]
	main.player.attacks.flavors.moment("main_dish", "eggs", at(0, 4), Vector2.ZERO, [], 10.0)
	await frames(6)
	await shot("recipe_carbonara")
	await frames(14)
	check(around.all(func(enemy: Enemy) -> bool: return enemy.global_position.distance_to(at(0, 4)) < 1.4 * TILE), "a hatching pulls them together")
	main.player.attacks.flavors.moment("main_dish", "ricochet", at(0, 4), Vector2.ZERO, [], 10.0)


func _test_shakshuka() -> void:
	await ready(at(-6, 4), SHAKSHUKA, "shakshuka")
	var enemy := still_enemy(at(-5, 4))
	enemy.vitals.health = 1.0
	await aim_at(enemy)
	await click(MOUSE_BUTTON_RIGHT)
	await frames(10)
	check(get_nodes_in_group(HotPan.PANS).size() == 1, "a kill leaves a pan")
	check(not is_instance_valid(enemy), "it's dead")
	main.player.global_position = get_nodes_in_group(HotPan.PANS)[0].global_position
	await frames(8)
	await shot("recipe_shakshuka")
	check(main.player.is_hurried(), "standing in it")
	main.player._reload = 1.0
	await frames(20)
	check(absf(main.player._reload - (1.0 - 20.0 / 60.0 * 1.6)) < 0.04, "you attack faster (%.2f)" % main.player._reload)
	main.player.global_position = at(-10, 4)
	await frames(12)
	check(not main.player.is_hurried(), "but not outside")
	for i in 5:
		enemy = still_enemy(at(-4 + i * 3, 0))
		main.player.attacks.strike("appetizer", Hit.new(1000.0), enemy, 0)
	await frames(2)
	check(get_nodes_in_group(HotPan.PANS).size() == 3, "at most three")
	enemy = still_enemy(at(0, 5))
	main.player.attacks.strike("main_dish", Hit.new(1000.0), enemy, 0)
	await frames(400)
	check(get_nodes_in_group(HotPan.PANS).is_empty(), "not from the primary, and they cool down")


func _test_creme_brulee() -> void:
	await ready(at(-6, 4), CREME_BRULEE, "creme_brulee")
	var hurt := func() -> float:
		main.player._safe_left = 0.0
		main.player._hurt_safe = 0.0
		return main.player.take_hit(Hit.new(10.0))
	check(hurt.call() > 0.0, "nothing before a dash")
	await dash(KEY_D)
	check(main.player.shell_left > 0.0, "a dash puts sugar around you")
	await shot("recipe_creme_brulee")
	var near := still_enemy(main.player.global_position + Vector2(40, 0))
	await frames(2)
	near.vitals.end_effect("fire")
	var before := lost(near)
	check(hurt.call() == 0.0 and main.player.shell_left == 0.0, "it takes one hit")
	check(lost(near) - before >= main.run.stat("attack_damage") * 2.0 - 0.01, "and its splinters hurt (%s)" % (lost(near) - before))
	await frames(5)
	await shot("recipe_creme_brulee_breaks")
	check(hurt.call() > 0.0, "only one")
	main.player.dodge_wait = 0.0
	await dash(KEY_A)
	check(main.player.shell_left == 0.0, "and no new one right away")
	main.player._shell_wait = 0.0
	main.player.dodge_wait = 0.0
	await dash(KEY_A)
	check(main.player.shell_left > 0.0, "but later")
	await frames(200)
	check(main.player.shell_left == 0.0, "it melts if nothing hits you")


func _test_trail_mix() -> void:
	await ready(at(-6, 4), TRAIL_MIX, "trail_mix")
	var speed := func() -> float:
		main.player.global_position = at(-6, 4)
		var from := main.player.global_position.x
		key(KEY_D, true)
		await frames(20)
		key(KEY_D, false)
		return main.player.global_position.x - from
	var normal: float = await speed.call()
	await dash(KEY_A)
	await frames(120)
	var fast: float = await speed.call()
	check(absf(fast / normal - 1.35) < 0.06, "fast long after a dash (%.2f)" % (fast / normal))
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	fast = await speed.call()
	check(absf(fast / normal - 1.0) < 0.06, "until you attack (%.2f)" % (fast / normal))


func _test_hot_toddy() -> void:
	for secondary: String in ["big_ladle", "rolling_pin", "pot_lid", "pepper_bomb"]:
		main.run.hold(secondary)
		await ready(at(-6, 4), HOT_TODDY, "hot_toddy")
		main.run.refill_potions()
		await tap(KEY_Q)
		check(main.player._twice == 5, "works at full health")
		var enemy := still_enemy(at(-5, 4))
		main.player.vitals.health = main.player.vitals.max_health
		await aim_at(enemy)
		await click(MOUSE_BUTTON_RIGHT)
		await frames(3)
		if secondary == "big_ladle":
			await shot("recipe_hot_toddy")
		check(main.player._twice == 4, "%s uses one up" % secondary)
		check(get_nodes_in_group(Ghost.GHOSTS).is_empty(), "no ghost that copies everything")
		var first := lost(enemy)
		enemy.global_position = at(-5, 4)
		await frames(100)
		check(not is_instance_valid(enemy) or lost(enemy) > first, "%s happens twice (%s)" % [secondary, first])
	main.run.hold(main.run.home_secondary)
	for i in 5:
		main.player._reload = 0.0
		await click(MOUSE_BUTTON_LEFT)
		await frames(2)
	check(main.player._twice == 0, "then it's gone")


# The Garden, the Caravan and the Bakery.

func specials() -> Node:
	return main.player.attacks.specials


func hit_with(dish: String, victim: Enemy, damage: float = 10.0) -> void:
	main.player.attacks.strike(dish, Hit.new(damage), victim, 0)


## Lets it dash again right away.
func dash_through(from: Vector2, code: Key = KEY_D) -> void:
	main.player.global_position = from
	main.player.dodge_wait = 0.0
	await frames(2)
	await dash(code)


func shots_of(script: GDScript) -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return node.get_script() == script and not node.is_queued_for_deletion())


func _test_garden() -> void:
	await ready(at(-10, 5), {"main_dish/topping/0": "tomato:1", "main_dish/extra/0": "onion:1", "main_dish/spice/0": "garlic:1"}, "ratatouille")
	var foes := [still_enemy(at(-6, -5)), still_enemy(at(0, -5)), still_enemy(at(6, -5)), still_enemy(at(0, 7))]
	for i in 3:
		hit_with("main_dish", foes[i])
	check(foes.slice(0, 3).all(func(foe: Enemy) -> bool: return lost(foe) == 10.0) and specials().hits() == ([3, 4] as Array[int]), "three normal hits")
	hit_with("main_dish", foes[3])
	await shot("recipe_ratatouille")
	check(foes.slice(0, 3).all(func(foe: Enemy) -> bool: return lost(foe) == 15.0) and lost(foes[3]) == 10.0, "the fourth lands them again (%s)" % [foes.map(lost)])
	hit_with("main_dish", foes[3])
	check(lost(foes[3]) == 20.0 and specials().hits()[0] == 1, "and it starts over")

	await ready(at(-10, 4), {"appetizer/topping/0": "carrot:1", "appetizer/spice/0": "pepper:1", "appetizer/spice/1": "salt:1"}, "roast_carrots")
	var foe := still_enemy(at(-7, 4))
	hit_with("appetizer", foe, 1000.0)
	await frames(3)
	check(get_nodes_in_group("patches").size() == 1, "a kill leaves a slick")
	foe = still_enemy(at(-7, 4))
	await frames(12)
	await shot("recipe_roast_carrots")
	await frames(150)
	check(foe.global_position.x > at(5, 0).x and lost(foe) > 5.0, "whoever is on it slides into a wall (%.1f, %s)" % [(foe.global_position.x - main.room.position.x) / TILE, lost(foe)])

	await ready(at(0, 4), {"main_dish/carb/0": "peas:1", "main_dish/spice/0": "salt:1", "main_dish/spice/1": "pepper:1"}, "pea_soup")
	var hunter := add_enemy("tomato", at(0, -2))
	hunter.vitals.max_health = 10000.0
	hunter.vitals.health = 9000.0
	for i in 5:
		hit_with("main_dish", hunter, 1.0)
	check(specials()._fog == null, "not yet")
	hit_with("main_dish", hunter, 1.0)
	await frames(20)
	await shot("recipe_pea_soup")
	hunter._cooldown = 0.0
	var seen := false
	for i in 150:
		await frames(1)
		seen = seen or hunter.state == Enemy.State.WINDUP
	check(is_instance_valid(specials()._fog) and not seen, "nobody sees you in the fog")
	main.player.global_position = at(-9, 5)
	for i in 400:
		await frames(1)
		seen = seen or hunter.state == Enemy.State.WINDUP
	check(seen, "but outside they do")

	await ready(at(-8, 4), {"dessert/sweetener/0": "honey:1", "dessert/base/0": "egg:1", "dessert/texture/0": "flour:1"}, "honey_cake")
	foes = [still_enemy(at(-6.5, 4)), still_enemy(at(-6.5, 0))]
	await dash_through(at(-8, 4))
	check(get_nodes_in_group("strings").is_empty(), "one alone isn't tied")
	await dash_through(at(-8, 0))
	check(get_nodes_in_group("strings").size() == 1, "the next one is")
	await shot("recipe_honey_cake")
	var before := lost(foes[0])
	foes[1].take_hit(Hit.new(20.0))
	check(is_equal_approx(lost(foes[0]) - before, 12.0), "they share what hurts (%s)" % (lost(foes[0]) - before))

	await ready(at(-8, 4), {"side/base/0": "tomato:1", "side/spice/0": "salt:1", "side/spice/1": "pepper:1"}, "tomato_salad")
	check(main.run.rooted == 1.5, "standing still plants you")
	var reach := func(weapon: Dictionary) -> float: return weapon.get("range", weapon.get("radius", weapon.get("distance", 0.0)))
	check(is_equal_approx(reach.call(main.run.weapon("main_dish")), reach.call(Data.weapons[main.run.fitted("head")]) * 1.5), "weapons reach further")
	check(is_equal_approx(reach.call(main.run.weapon("appetizer")), reach.call(Data.weapons[main.run.secondary]) * 1.5), "both of them")
	await shot("recipe_tomato_salad")
	check(not main.player.fling(Vector2(100, 0)), "and nothing throws you")
	key(KEY_D, true)
	await frames(4)
	key(KEY_D, false)
	check(main.run.rooted == 1.0 and reach.call(main.run.weapon("appetizer")) == reach.call(Data.weapons[main.run.secondary]) and main.player.fling(Vector2(1, 0)), "until you walk")

	await ready(at(-5, 4), {"drink/liquid/0": "lemon:1", "drink/flavor/0": "carrot:1", "drink/enhancement/0": "honey:1"}, "garden_tonic")
	main.run.refill_potions()
	foe = still_enemy(at(-4, 4))
	foe.vitals.health = 50.0
	await tap(KEY_Q)
	check(shots_of(TonicPlant).size() == 1, "works at full health")
	main.player.vitals.health = 50.0
	await frames(125)
	await shot("recipe_garden_tonic")
	check(main.player.vitals.health >= 58.0 and foe.vitals.health >= 60.0, "it heals both (%s, %s)" % [main.player.vitals.health, foe.vitals.health])
	main.player.global_position = at(4, 4)
	var health := main.player.vitals.health
	await frames(60)
	check(main.player.vitals.health == health, "not from over there")
	await frames(330)
	check(shots_of(TonicPlant).is_empty(), "it withers")


func _test_caravan() -> void:
	await ready(at(-10, 5), {"main_dish/protein/0": "drumstick:1", "main_dish/spice/0": "curry:1", "main_dish/spice/1": "ginger:1"}, "curry")
	var foe := still_enemy(at(-6, 4))
	var beside := still_enemy(at(-5, 4))
	hit_with("main_dish", foe)
	check(specials()._heats.size() == 1 and lost(beside) == 0.0, "a hit leaves heat")
	await frames(40)
	await shot("recipe_curry")
	foe.global_position = at(-3, 4)
	beside.global_position = at(-5, 4.5)
	await frames(2)
	await shot("recipe_curry_heat")
	foe.global_position = at(-6, 4)
	hit_with("main_dish", foe)
	check(specials()._heats.is_empty() and lost(beside) >= 8.0, "the next one near it erupts, and hurts others (%s)" % lost(beside))
	for i in 6:
		hit_with("main_dish", still_enemy(at(-6 + 3 * i, -5)))
	check(specials()._heats.size() == 4, "four at most")

	await ready(at(-10, 5), {"appetizer/protein/0": "almond:1", "appetizer/carb/0": "date:1", "appetizer/topping/0": "cheese:1"}, "stuffed_dates")
	foe = still_enemy(at(-6, 4))
	beside = still_enemy(at(0, 4))
	hit_with("appetizer", foe, 10.0)
	hit_with("appetizer", beside, 10.0)
	check(get_nodes_in_group(DateBomb.BOMBS).size() == 1, "one bomb at a time")
	await frames(40)
	check(shots_of(DateBomb)[0].carrier == foe, "nobody to hand it to")
	beside.global_position = at(-5, 4)
	await frames(3)
	await shot("recipe_stuffed_dates")
	check(shots_of(DateBomb)[0].carrier == beside and shots_of(DateBomb)[0].passes == 1, "touching passes it on")
	foe.global_position = at(6, -4)
	var before := lost(beside)
	var other := lost(foe)
	await frames(170)
	check(get_nodes_in_group(DateBomb.BOMBS).is_empty() and lost(beside) - before >= 19.9 and lost(foe) - other < 15.0, "it goes off with whoever has it, harder (%s, %s)" % [lost(beside) - before, lost(foe) - other])

	await ready(at(-8, 4), {"dessert/base/0": "lemon:1", "dessert/sweetener/0": "sugar:1", "dessert/garnish/0": "prickly_pear:1"}, "prickly_pear_sorbet")
	await dash_through(at(-5, 3), KEY_S)
	check(shots_of(Spikes).size() == 1, "a dash leaves spikes")
	main.player.global_position = at(-1, 5)
	foe = still_enemy(at(-7, 5))
	foe._push_velocity = Vector2(900, 0)
	foe._push_left = 0.5
	await frames(12)
	await shot("recipe_prickly_pear_sorbet")
	await frames(25)
	check(foe.global_position.x < at(-4.5, 0).x and lost(foe) > 0.0 and foe.vitals.stacks("chill") > 0, "enemies can't get through (%.1f, %s)" % [(foe.global_position.x - main.room.position.x) / TILE, lost(foe)])
	main.player.global_position = at(-6, 5)
	key(KEY_D, true)
	await frames(24)
	key(KEY_D, false)
	check(main.player.global_position.x > at(-4.5, 0).x, "you can")
	await frames(230)
	check(shots_of(Spikes).is_empty(), "they melt")

	await ready(at(-8, 4), {"side/base/0": "almond:1", "side/spice/0": "curry:1", "side/spice/1": "ginger:1"}, "spiced_nuts")
	foe = still_enemy(at(0, -5))
	hit_with("main_dish", foe)
	check(lost(foe) == 10.0, "nothing while you stand")
	for code: Key in [KEY_D, KEY_A]:
		key(code, true)
		await frames(92)
		key(code, false)
	check(specials().walked_share() == 1.0, "three seconds on your feet (%s)" % specials().walked_share())
	await shot("recipe_spiced_nuts")
	hit_with("main_dish", foe)
	check(is_equal_approx(lost(foe), 35.0) and specials().walked_share() == 0.0, "one much harder hit (%s)" % lost(foe))
	key(KEY_D, true)
	await frames(60)
	key(KEY_D, false)
	await frames(20)
	check(specials().walked_share() == 0.0, "stopping loses it")

	await ready(at(-8, 4), {"main_dish/protein/0": "almond:1", "main_dish/spice/0": "chili:1", "main_dish/spice/1": "coffee:1"}, "mole")
	foe = still_enemy(at(0, -5))
	hit_with("main_dish", foe)
	check(lost(foe) == 0.0, "the first hit does nothing")
	await frames(30)
	await shot("recipe_mole")
	main.player.attacks.ends.clear()  # or an Almond joins them up
	hit_with("main_dish", foe)
	check(lost(foe) == 10.0, "the others do")
	await frames(100)
	check(is_equal_approx(lost(foe), 35.0), "then it lands, with half of the rest (%s)" % lost(foe))
	main.player.attacks.ends.clear()
	hit_with("main_dish", foe)
	check(is_equal_approx(lost(foe), 45.0), "not again right away")
	foe = still_enemy(at(4, -5))
	hit_with("main_dish", foe)
	foe.vitals.kill()
	await frames(130)

	await ready(at(-8, 4), {"drink/liquid/0": "lemon:1", "drink/flavor/0": "ginger:1", "drink/enhancement/0": "sugar:1"}, "mint_tea")
	main.run.refill_potions()
	foe = add_enemy("onion", at(10, 4))
	foe.vitals.health -= 1.0
	foe._cooldown = 100.0
	await frames(30)
	var x := foe.global_position.x
	await frames(60)
	var normal := x - foe.global_position.x
	await tap(KEY_Q)
	x = foe.global_position.x
	await frames(60)
	await shot("recipe_mint_tea")
	check(absf((x - foe.global_position.x) / normal - 0.5) < 0.08, "everyone else at half speed (%.2f)" % ((x - foe.global_position.x) / normal))
	await frames(190)
	x = foe.global_position.x
	await frames(30)
	check((x - foe.global_position.x) * 2.0 / normal > 0.9 or foe.global_position.distance_to(main.player.global_position) < 200.0, "for a while")
	check(foe.is_physics_processing() and foe.sprite.self_modulate == Color.WHITE, "all back to normal")


func _test_bakery() -> void:
	await ready(at(-10, 5), {"main_dish/protein/0": "egg:1", "main_dish/carb/0": "bread:1", "main_dish/extra/0": "cheese:1"}, "croque_madame")
	var foe := still_enemy(at(-6, -4))
	var beside := still_enemy(at(-5, -4))
	var far := still_enemy(at(4, -4))
	var count := main.room.enemies.size()
	hit_with("main_dish", foe)
	await frames(6)
	await shot("recipe_croque_madame")
	check(main.room.enemies.size() == count - 1 and not is_instance_valid(beside), "two become one")
	check(is_equal_approx(foe.vitals.max_health, 150.0 * 1.75) and lost(foe) == 10.0, "with one health bar (%s)" % foe.vitals.max_health)
	far.global_position = at(-5, -4)
	await frames(3)
	check(not is_instance_valid(far) or is_instance_valid(far) and main.room.enemies.size() == count - 1, "it has to melt first")
	await clear_enemy()
	var egg := add_enemy("egg", at(-6, -4))
	egg.asleep = 1000.0
	var dough := add_enemy("dough", at(-5, -4))
	dough.asleep = 1000.0
	hit_with("main_dish", egg, 5.0)
	await frames(6)
	check(main.room.enemies.size() == 1, "nothing crawls out of the other one (%d)" % main.room.enemies.size())

	await ready(at(-8, 4), {"dessert/garnish/0": "strawberry:1", "dessert/texture/0": "flour:1", "dessert/base/0": "butter:1"}, "strawberry_tart")
	foe = still_enemy(at(-6.5, 4))
	beside = still_enemy(at(-6.5, 4.8))
	for i in 3:
		foe.global_position = at(-6.5, 4)
		beside.global_position = at(-6.5, 4.8)
		await dash_through(at(-8, 4.4))
	check(Tag.of(foe, "slice").count == 3 and Tag.of(beside, "slice").count == 3 and lost(foe) < 30.0, "slices add up")
	await shot("recipe_strawberry_tart")
	var before := lost(foe)
	foe.vitals.max_health = 1000.0
	foe.vitals.health = 1000.0 - before
	beside.vitals.max_health = 1000.0
	await dash_through(at(-8, 4.4))
	check(is_equal_approx(lost(foe) - before, main.run.stat("attack_damage") * 8.0) and Tag.of(foe, "slice") == null, "the eighth serves them (%s)" % (lost(foe) - before))

	await ready(at(-8, 4), {"dessert/texture/0": "egg:1", "dessert/sweetener/0": "sugar:1", "dessert/base/0": "lemon:1"}, "meringue")
	foe = still_enemy(at(-2.5, 4))
	main.player.dodge_wait = 0.0
	key(KEY_D, true)
	await tap(KEY_SPACE)
	key(KEY_D, false)
	await frames(6)
	await shot("recipe_meringue")
	check(main.player.sprite.position.y < -20.0 and main.player._safe_left > 0.0, "it's a leap")
	await frames(16)
	check(foe.global_position.x > at(-1.5, 0).x or foe.global_position.x < at(-3.5, 0).x, "and landing pushes (%.1f)" % ((foe.global_position.x - main.room.position.x) / TILE))
	check(lost(foe) > 0.0 and main.player.sprite.position.y == 0.0, "back on the floor")

	await ready(at(-8, 4), {"side/base/0": "flour:1", "side/spice/0": "ginger:1", "side/spice/1": "salt:1"}, "gingerbread")
	check(get_nodes_in_group(Decoy.DECOYS).is_empty(), "not alone")
	var hunter := add_enemy("tomato", at(-4, -5))
	hunter.vitals.max_health = 10000.0
	hunter.vitals.health = 9000.0
	hunter._cooldown = 100.0
	key(KEY_D, true)
	await frames(110)
	check(get_nodes_in_group(Decoy.DECOYS).size() == 1, "walking leaves one")
	await frames(20)
	key(KEY_D, false)
	var decoy: Decoy = get_nodes_in_group(Decoy.DECOYS)[0]
	await frames(20)
	await shot("recipe_gingerbread")
	check(hunter.target == decoy, "they go for it")
	var health := main.player.vitals.health
	for i in 4:
		decoy._hurt_safe = 0.0
		decoy.take_hit(Hit.new(500.0))
	hunter.state = Enemy.State.CHASE
	await frames(45)
	check(not is_instance_valid(decoy) and hunter.target == main.player and main.player.vitals.health == health, "three bites, and it's you again")

	await ready(at(-8, 4), {"main_dish/protein/0": "egg:1", "main_dish/carb/0": "bread:1", "main_dish/topping/0": "honey:1"}, "bread_pudding")
	foe = still_enemy(at(0, -5))
	var hurt := main.player.take_hit(Hit.new(10.0).of("arcane"))
	check(hurt > 0.0 and specials().soaked == hurt, "it soaks up what hurts you")
	await shot("recipe_bread_pudding")
	hit_with("main_dish", foe)
	check(is_equal_approx(lost(foe), 10.0 + 3.0 * hurt) and specials().soaked == 0.0, "and lets it out (%s)" % lost(foe))
	main.player._hurt_safe = 0.0
	main.player.take_hit(Hit.new(10.0))
	await frames(125)
	before = lost(foe)
	hit_with("main_dish", foe)
	check(is_equal_approx(lost(foe) - before, 10.0), "not after two seconds")

	await ready(at(-8, 4), {"drink/liquid/0": "strawberry:1", "drink/flavor/0": "coffee:1", "drink/enhancement/0": "sugar:1"}, "hot_chocolate")
	main.run.refill_potions()
	foe = still_enemy(at(0, -5))
	main.player.vitals.health = 20.0
	await tap(KEY_Q)
	var healed := main.player.vitals.health - 20.0
	check(healed > 0.0 and specials().has_second_cup(), "a normal potion")
	await shot("recipe_hot_chocolate")
	main.player.vitals.health = 20.0
	main.player.attacks.specials.room_cleared()
	check(is_equal_approx(main.player.vitals.health - 20.0, healed) and not specials().has_second_cup(), "and once more when the room is cleared")
	main.player.attacks.specials.room_cleared()
	check(is_equal_approx(main.player.vitals.health - 20.0, healed), "only once")

	# Two recipes in one dish don't get in each other's way.
	await clear_enemy()
	main.run.cooking.clear_meal()
	await eat({"dessert/texture/0": "egg:1", "dessert/sweetener/0": "sugar:1", "dessert/base/0": "lemon:1", "dessert/garnish/0": "prickly_pear:1"})
	still_enemy(at(-6, 5))
	await dash_through(at(-8, 5))
	await frames(8)
	check(shots_of(Spikes).size() == 1 and main.player.global_position.x > at(-5, 0).x, "a leap that leaves spikes")
	# Nothing lasts into the next room.
	main.player.start_room()
	check(main.run.rooted == 1.0 and specials()._slices == 0 and specials()._melting.is_empty(), "a new room starts fresh")


# The Pressed Pages.

func _test_pressed() -> void:
	await ready(at(-10, 0), {"main_dish/protein/0": "drumstick:3:heirloom", "main_dish/extra/0": "carrot:1", "main_dish/topping/0": "onion:1"}, "sunday_roast")
	var you := get_nodes_in_group(Second.SECONDS_OF_YOU)
	check(you.size() == 1 and you[0].position.distance_to(main.player.global_position) > 20.0, "a second you, beside you")
	var foe := still_enemy(at(4, 0))
	foe.vitals.max_health = 10000.0
	foe.vitals.health = 10000.0
	key(KEY_D, true)
	await frames(55)
	key(KEY_D, false)
	check(you[0].position.x > at(-10, 0).x and you[0].position.x < main.player.global_position.x, "it follows (%s, %s)" % [you[0].position.x - at(0, 0).x, main.player.global_position.x - at(0, 0).x])
	await shot("recipe_sunday_roast")
	main.player._use("main_dish")
	check(you[0]._waiting.size() == 1, "and copies you")
	await frames(30)
	check(you[0]._waiting.is_empty(), "a moment later")
	main.run.cooking.clear_meal()
	await frames(3)
	check(get_nodes_in_group(Second.SECONDS_OF_YOU).is_empty(), "gone with the meal")

	await ready(at(-10, 5), {"appetizer/protein/0": "fish:3:smoked", "appetizer/topping/0": "honey:1", "appetizer/spice/0": "salt:1"}, "smokehouse")
	for x: float in [-6.0, 0.0, 6.0]:
		still_enemy(at(x, -4))
	await frames(2)
	for enemy: Enemy in main.room.enemies.duplicate():
		enemy.vitals.kill()
	await frames(25)
	check(get_nodes_in_group(Heap.HEAPS).size() == 3, "all that dies smolders")
	foe = still_enemy(at(6.8, -4))
	var far := still_enemy(at(0, 6))
	await shot("recipe_smokehouse")
	main.player.global_position = at(-6, -4)
	await frames(10)
	check(get_nodes_in_group(Heap.HEAPS).size() == 3, "walking over it does nothing")
	await dash_through(at(-7.5, -4))
	await frames(30)
	check(get_nodes_in_group(Heap.HEAPS).is_empty() and lost(foe) > 5.0 and lost(far) == 0.0, "a dash sets all of it off (%s)" % lost(foe))
	foe.vitals.kill()
	await frames(5)
	specials().exploded(at(0, 0), 20.0)
	check(get_nodes_in_group(Heap.HEAPS).size() == 1, "not from over there")
	specials().exploded(at(6, -4), 60.0)
	check(get_nodes_in_group(Heap.HEAPS).is_empty(), "or something that explodes there")
	await frames(20)

	await ready(at(-8, 4), {"drink/flavor/0": "coffee:3:dark_roast", "drink/liquid/0": "strawberry:1", "drink/enhancement/0": "cheese:1"}, "affogato")
	main.run.refill_potions()
	foe = add_enemy("onion", at(8, 4))
	foe._cooldown = 100.0
	await frames(30)
	await tap(KEY_Q)
	var x := foe.global_position.x
	hit_with("main_dish", foe)
	hit_with("main_dish", foe)
	await frames(60)
	await shot("recipe_affogato")
	check(absf(foe.global_position.x - x) < 2.0 and lost(foe) == 0.0, "time stands still (%s)" % lost(foe))
	await frames(130)
	check(lost(foe) >= 20.0 and foe.is_physics_processing(), "and then all of it lands (%s)" % lost(foe))
	await frames(30)
	check(foe.global_position.x < x - 3.0 and foe.sprite.self_modulate == Color.WHITE, "it goes on")

	await ready(at(-8, 4), {"main_dish/protein/0": "mushroom:3:wild", "main_dish/topping/0": "honey:1", "main_dish/carb/0": "peas:1"}, "foragers_plate")
	specials().room_cleared()
	await frames(30)
	await shot("recipe_foragers_plate")
	var two := main.room.get_children().filter(func(node: Node) -> bool: return node is Forage)
	check(two.size() == 2, "two mushrooms after a fight")
	var to: String = two[1].to
	main.player.global_position = two[1].global_position
	await frames(2)
	check("into" in main.prompt.text or main.prompt.visible, "it says what it does")
	await tap(KEY_E)
	await frames(3)
	check(to in main.run.cooking.flavors("main_dish") and main.room.get_children().all(func(node: Node) -> bool: return not node is Forage), "you get that one, and the other goes")
	main.run.cooking.clear_meal()


func texts(node: Node) -> String:
	var all: String = node.text + "\n" if node is Label or node is Button else ""
	for child in node.get_children():
		all += texts(child)
	return all


func chapters_fit() -> bool:
	var list := main.recipe_book.chapters
	var needs := list.global_position + list.get_combined_minimum_size()
	if needs.y > 705.0 or needs.x > 1257.0:
		print("the book needs ", needs)
	return needs.y <= 705.0 and needs.x <= 1257.0


func _test_book() -> void:
	var cooking := main.run.cooking
	cooking.known_mixes.clear()
	cooking.pages.clear()
	for id: String in ["carbonara", "creme_brulee", "chowder", "hot_toddy"]:
		cooking.pages[id] = true
	for id: String in ["popcorn", "shakshuka"]:
		cooking.known_mixes[id] = true
	await toggle_station()
	main.station.select("main_dish/protein/0")
	await frames(3)
	await shot("book_station")
	var hints := main.station.combo_list.get_children().filter(func(node: Node) -> bool: return node is StationLine)
	check(hints.size() == 2 and "Carbonara" in texts(main.station.combo_list) and not "Hot Toddy" in texts(main.station.combo_list), "the station shows what torn pages say about this dish")
	check("2 / 30" in main.station.book_button.text, "how many you've cooked")
	main.station.book_button.pressed.emit()
	await frames(4)
	await shot("book")
	var book := main.recipe_book
	var all := texts(book)
	check(book.visible and not main.station.visible and paused, "the book opens")
	check(book.pages.size() == 12 and all.count("???") == 6, "twelve pages on the first sheet, six empty (%d)" % all.count("???"))
	check("The Tide   0 of 4" in all and "kept them all alive" in all, "in chapters")
	check("Explosions throw kernels" in all and "box without a lid" in all and not "hatching pulls" in all, "says what you know, and riddles for the rest")
	check(chapters_fit(), "all of it fits")
	for id: String in Data.twists.recipes:
		cooking.known_mixes[id] = true
	book.open()
	await frames(4)
	await shot("book_whole")
	all = texts(book)
	check("The First Cookbook is whole" in all and "The sea was the first soup" in all and chapters_fit(), "a whole book tells its story, and still fits")
	for sheet: String in ["The Caravan", "The Bakery"]:
		book.turn_button.pressed.emit()
		await frames(4)
		await shot("book_" + sheet.to_lower().replace(" ", "_"))
		all = texts(book)
		check(sheet in all and not "The Tide" in all and chapters_fit(), "%s has its own sheet, and fits" % sheet)
		check(book.pages.size() == 12, "all its pages")
	for recipe: String in Data.twists.recipes:
		cooking.known_mixes.erase(recipe)
		cooking.pages[recipe] = true
	for i in 3:
		book.turn_button.pressed.emit()
		await frames(4)
		check(chapters_fit(), "riddles fit as well")
		if i == 1:
			await shot("book_riddles")
	cooking.pages.clear()
	for id: String in ["carbonara", "creme_brulee", "chowder", "hot_toddy"]:
		cooking.pages[id] = true
	book.turn()
	cooking.known_mixes.clear()
	for id: String in ["popcorn", "shakshuka"]:
		cooking.known_mixes[id] = true
	await tap(KEY_ESCAPE)
	check(main.station.visible and not book.visible and paused, "back to the station")
	await tap(KEY_ESCAPE)
	check(not main.station.visible and not paused, "and to the kitchen")
	# With a controller: up from the slots to the button, and B to go back.
	await toggle_station()
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_UP
	event.pressed = true
	Input.parse_input_event(event)
	await frames(8)
	var cursor: PadCursor = main.station.get_children().filter(func(node: Node) -> bool: return node is PadCursor)[0]
	var up := event.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await frames(3)
	cursor._go_to(main.station.slots["main_dish/protein/0"])
	for i in 4:
		cursor.move(Vector2i.UP)
	check(cursor.current in [main.station.book_button, main.station.close_button], "a controller gets to the top row")
	cursor._go_to(main.station.close_button)
	cursor.move(Vector2i.LEFT)
	check(cursor.current == main.station.book_button, "and to the book")
	for pressed: bool in [true, false]:
		event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(3)
	check(book.visible, "A opens it")
	for pressed: bool in [true, false]:
		event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_B
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(3)
	check(main.station.visible and not book.visible, "B closes it")
	await tap(KEY_ESCAPE)
