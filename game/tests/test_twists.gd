extends "res://tests/scene_test.gd"
## What the forms and flavors from a meal do, with every kind of weapon and together. Must print TWISTS OK.
## With "-- --part=forms", "flavors" or "pairs" it does only that part, so they can run at the same time.

const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Recipe := preload("res://scripts/core/recipe.gd")
const Strings := preload("res://scripts/game/strings.gd")
const Imp := preload("res://scripts/game/imp.gd")
const Ghost := preload("res://scripts/game/ghost.gd")
const RICOCHET := {"main_dish/protein/0": "clam:2"}
const SPREAD := {"main_dish/carb/0": "peas:2"}
const BURST := {"main_dish/carb/0": "corn:2"}
const SECONDARIES := ["big_ladle", "rolling_pin", "pot_lid", "pepper_bomb"]

var save := ""
var acted: Array[String] = []  # forms that had their moment


func _run() -> void:
	var part := "all"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	save = "user://test_twists_%s_%d.json" % [part, OS.get_process_id()]
	DirAccess.remove_absolute(save)
	await start_game(save)
	Feel.on = shots != ""
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	await frames(3)
	main.player.attacks.flavors.acted.connect(func(form: String, _flavors: Array[String]) -> void: acted.append(form))
	if part in ["all", "forms"]:
		await _test_ricochet_enemies()
		await _test_ricochet_walls()
		await _test_ricochet_pan()
		await _test_spread()
		await _test_burst()
		await _test_leftovers()
		await _test_claws()
		await _test_blooms()
		await _test_dash_shot()
		await _test_jet()
		await _test_ball()
		await _test_beat()
		await _test_line()
		await _test_cherry()
		await _test_ghost()
		await _test_ghost_weapons()
		await _test_everything()
	if part in ["all", "flavors"]:
		await _test_places()
		await _test_sticky()
		await _test_pushes()
		await _test_small_attacks()
		await _test_strings()
		await _test_whirlpool()
		await _test_tipsy()
		await _test_spines()
		await _test_doughballs()
		await _test_frost()
		await _test_desert()
		await _test_bakery()
		await _test_feast()
		await _test_echo()
		await _test_specials()
		await _test_dash_and_steps()
	if part in ["all", "pairs"]:
		await _test_every_pair()
		await _test_every_weapon()
	if part in ["all", "heads"]:
		await _test_every_head()
	DirAccess.remove_absolute(save)
	finish("TWISTS")


## An empty room with the player somewhere, a meal, and time to reload.
func ready(spot: Vector2, meal: Dictionary, chef: String = "button") -> void:
	await clear_enemy()
	main._clear_shots()
	main.run.cooking.clear_meal()
	main.run.choose_chef(chef)
	if not meal.is_empty():
		await eat(meal)
	main.player.global_position = spot
	main.player.vitals.heal(1000.0)
	await frames(75)


func dash(code: Key) -> void:
	key(code, true)
	await tap(KEY_SPACE)
	key(code, false)
	await frames(12)


func _test_ricochet_enemies() -> void:
	await ready(at(-6, 4), RICOCHET)
	var line: Array[Enemy] = [still_enemy(at(-2, 4)), still_enemy(at(-1, 6.5)), still_enemy(at(1.5, 5)), still_enemy(at(4.5, 4))]
	await aim_at(line[0])
	await click(MOUSE_BUTTON_LEFT)
	await frames(14)
	await shot("twist_ricochet")
	await frames(40)
	check(lost(line[0]) == 13.0, "the first is hit fully (%s)" % lost(line[0]))
	check(is_equal_approx(lost(line[1]), 13.0 * 0.7) and is_equal_approx(lost(line[2]), 13.0 * 0.49), "then two more, weaker each time (%s, %s)" % [lost(line[1]), lost(line[2])])
	check(lost(line[3]) == 0.0, "Choice quality ricochets twice")


func _test_ricochet_walls() -> void:
	# One bounce, as a second one off a crate may well find the enemy.
	await ready(at(15, 5), {"main_dish/protein/0": "clam:1"})
	var enemy := still_enemy(at(17.6, 1))
	await point_at(screen(at(18.4, 5)))  # away from it
	await click(MOUSE_BUTTON_LEFT)
	await frames(40)
	check(lost(enemy) == 0.0, "a wall doesn't send it just anywhere (%s)" % lost(enemy))
	await ready(at(15, 5), RICOCHET)
	enemy = still_enemy(at(14.5, 3.5))
	await point_at(screen(at(18.4, 5)))
	await click(MOUSE_BUTTON_LEFT)
	await frames(40)
	check(lost(enemy) == 13.0, "off a wall, it turns to an enemy that way (%s)" % lost(enemy))


func _test_ricochet_pan() -> void:
	await ready(at(-6, 4), RICOCHET, "portobello")
	var near := still_enemy(at(-5, 4))
	var next := still_enemy(at(-1, 5))
	await aim_at(near)
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	check(is_equal_approx(lost(near), 32.5 * 1.49) and is_equal_approx(lost(next), 32.5 * 0.7), "the pan's hit jumps on too, and back if there is nobody else (%s, %s)" % [lost(near), lost(next)])


func _test_spread() -> void:
	await ready(at(-6, 4), SPREAD)
	await point_at(screen(at(0, 4)))
	await click(MOUSE_BUTTON_LEFT)
	check(get_nodes_in_group("shots").size() == 4, "four shots at once with Choice (%d)" % get_nodes_in_group("shots").size())
	await frames(4)
	await shot("twist_spread")
	await ready(at(-6, 4), SPREAD, "portobello")
	var ahead := still_enemy(at(-5, 4))
	var beside := still_enemy(at(-6, 5.4))
	await aim_at(ahead)
	await click(MOUSE_BUTTON_LEFT)
	await frames(2)
	await shot("twist_spread_pan")
	check(lost(ahead) == 30.0 and lost(beside) == 15.0, "a swing reaches round, at half power (%s, %s)" % [lost(ahead), lost(beside)])


func _test_burst() -> void:
	await ready(at(-6, 4), BURST)
	var crowd: Array[Enemy] = [still_enemy(at(-1, 4)), still_enemy(at(0.6, 4)), still_enemy(at(2.4, 4)), still_enemy(at(6, 4))]
	for enemy in crowd:
		enemy.vitals.health = 5.0
	await aim_at(crowd[0])
	await click(MOUSE_BUTTON_LEFT)
	await frames(13)
	await shot("twist_burst")
	await frames(40)
	check(main.room.enemies == ([crowd[3]] as Array[Enemy]), "a kill explodes, and sets off the next (%d left)" % main.room.enemies.size())
	# Burning counts as well, once it was hit.
	await ready(at(-6, 4), BURST)
	var burning := still_enemy(at(-1, 4))
	var near := still_enemy(at(0.5, 4))
	main.player.attacks.strike("main_dish", Hit.new(1.0, ["fire"]), burning, 0)
	burning.vitals.health = 1.0
	await frames(50)
	check(not is_instance_valid(burning) and lost(near) == 20.0, "so does one that burns to death (%s)" % lost(near))


func _test_leftovers() -> void:
	await ready(at(-6, 4), {"main_dish/protein/0": "egg:2"})
	var enemy := still_enemy(at(-2, 4))
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	await shot("form_egg")
	check(lost(enemy) == 13.0 and get_nodes_in_group("eggs/main_dish").size() == 1, "a hit leaves an egg (%s)" % lost(enemy))
	await frames(60)
	check(is_equal_approx(lost(enemy), 13.0 * 1.6) and get_nodes_in_group("eggs/main_dish").is_empty(), "that hatches, and leaves no more eggs (%s)" % lost(enemy))
	await ready(at(-6, 4), {"main_dish/protein/0": "mushroom:2"})
	enemy = still_enemy(at(-2, 4))
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	enemy.global_position = at(3, 4)
	await frames(60)
	await shot("form_puffball")
	check(lost(enemy) == 10.0 and get_nodes_in_group("puffballs/main_dish").size() == 1, "a puffball waits")
	enemy.global_position = at(-2, 4)
	await frames(10)
	check(lost(enemy) == 20.0, "until someone steps on it (%s)" % lost(enemy))


func _test_claws() -> void:
	await ready(at(-6, 4), {"main_dish/protein/0": "crab:2"})
	var enemy := still_enemy(at(0, 4))
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(10)
	await shot("form_claws")
	await frames(30)
	check(lost(enemy) >= 13.0 * 1.5, "claws snap shut where you aim (%s)" % lost(enemy))


func _test_blooms() -> void:
	await ready(at(-6, 4), {"main_dish/carb/0": "beet_heart:2"})
	var enemy := still_enemy(at(-2, 4))
	var other := still_enemy(at(1, 4))
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(20)
	check(lost(enemy) == 10.0 and get_nodes_in_group("blooms/main_dish").size() == 1, "a hit grows a flower (%s)" % lost(enemy))
	await frames(40)
	await shot("form_blooms")
	check(is_equal_approx(lost(enemy), 13.5), "which shoots (%s)" % lost(enemy))
	enemy.take_hit(Hit.new(1000.0))
	await frames(60)
	check(lost(other) >= 3.5, "at whoever is nearest (%s)" % lost(other))
	check(get_nodes_in_group("blooms/main_dish").size() == 1, "and its shots grow no more")
	await frames(260)
	check(get_nodes_in_group("blooms/main_dish").is_empty(), "then it wilts")


func _test_dash_shot() -> void:
	for chef: String in ["button", "portobello"]:
		await ready(at(-6, 4), {"dessert/garnish/0": "pepper:2"}, chef)
		var enemy := still_enemy(at(-5, 5.2) if chef == "portobello" else at(-4, 6))
		await aim_at(enemy)
		await dash(KEY_D)
		await frames(20)
		check(lost(enemy) > 0.0, "%s attacks while dashing (%s)" % [chef, lost(enemy)])
	await ready(at(-6, 4), {})
	await point_at(screen(at(0, 0)))
	await dash(KEY_D)
	check(get_nodes_in_group("shots").is_empty(), "but not without the twist")


func _test_ghost() -> void:
	await ready(at(-6, 4), {"dessert/base/0": "egg:2"})
	var enemy := still_enemy(at(-6, 0))
	await dash(KEY_D)
	var ghosts := get_nodes_in_group(Ghost.GHOSTS)
	check(ghosts.size() == 1 and ghosts[0].global_position.distance_to(at(-6, 4)) < 0.4 * TILE, "a dash leaves a ghost behind")
	# It aims at the same spot from where it is.
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(8)
	await shot("twist_ghost")
	await frames(30)
	check(lost(enemy) == 15.0, "it copies a shot at half power (%s)" % lost(enemy))
	await frames(230)
	check(get_nodes_in_group(Ghost.GHOSTS).is_empty(), "then it's gone")
	for i in 4:
		main.player._leave_ghost(5.0)
		await frames(2)
	check(get_nodes_in_group(Ghost.GHOSTS).size() == 3, "never more than three")
	main._clear_shots()


## The player is far away, so only the ghost can hit.
func _test_ghost_weapons() -> void:
	var expected := {"big_ladle": 7.5, "rolling_pin": 10.5, "pot_lid": 12.0, "pepper_bomb": 15.0}
	for weapon: String in expected:
		main.run.hold(weapon)
		await ready(at(-6, 4), {"dessert/base/0": "egg:2"})
		await dash(KEY_D)
		var ghost: Node2D = get_nodes_in_group(Ghost.GHOSTS)[0]
		main.player.global_position = at(10, -6)
		var enemy := still_enemy(at(-5, 4.0) if weapon != "pot_lid" else at(-4, 4))
		await aim_at(enemy)
		ghost.copy("appetizer", enemy.global_position)
		await frames(80)
		check(is_equal_approx(lost(enemy), expected[weapon]), "a ghost can use the %s (%s)" % [weapon, lost(enemy)])
		check(not is_instance_valid(main.player._lid), "without taking yours")
	main.run.hold(main.run.home_secondary)


## As if a meal with these had been eaten, at Choice quality.
func cook(dish: String, forms: Array, flavors: Array) -> void:
	var sum := {"stats": {}, "grants": [], "lasting": 1.0, "reactions": [], "forms": {}, "flavors": {}}
	for form: String in forms:
		sum.forms[form] = 2
	for flavor: String in flavors:
		sum.flavors[flavor] = 2
	sum.mixes = Recipe.mixes(sum.forms, sum.flavors)  # not the recipes that need exact ingredients
	main.run.cooking._active = {dish: sum}


## A moment at some spot, without the attack around it.
func moment(spot: Vector2, flavors: Array, victims: Array = [], way: Vector2 = Vector2.ZERO, form: String = "ricochet", also: Array = []) -> void:
	cook("main_dish", [form] + also, flavors)
	main.player.attacks.flavors.moment("main_dish", form, spot, way, victims, 10.0)


func _test_places() -> void:
	# Poison follows the way out of a bounce.
	await ready(at(-10, 5), {})
	var enemy := still_enemy(at(0, 4))
	var beside := still_enemy(at(-2, 2))
	moment(at(-2, 4), ["poison_trail"], [], Vector2.RIGHT)
	await frames(20)
	await shot("flavor_poison")
	check(enemy.vitals.stacks("poison") >= 1 and beside.vitals.stacks("poison") == 0, "lemon leaves a trail of poison")
	for flavor: String in ["acid_puddle", "fire_patch"]:
		await ready(at(-10, 5), {})
		enemy = still_enemy(at(0, 4))
		moment(at(0, 4), [flavor])
		await frames(10)
		check(enemy.vitals.stacks("acid" if flavor == "acid_puddle" else "fire") == 1, flavor)
		var health := main.player.vitals.health
		main.player.global_position = at(0, 5)
		await frames(20)
		check(main.player.vitals.health == health, "never hurts you")
	await frames(200)
	check(get_nodes_in_group("patches").is_empty(), "and it's gone after a while")
	# Butter: slides into a wall.
	await ready(at(5, 4), {})
	enemy = still_enemy(at(15, 4))
	moment(at(15, 4), ["butter"])
	await frames(50)
	check(enemy.global_position.x > at(17.0, 0).x and lost(enemy) == 15.0, "butter slides it into a wall (%.1f, %s)" % [enemy.global_position.x / TILE, lost(enemy)])
	# Stink: runs away instead of coming closer.
	await ready(at(-3, 4), {})
	enemy = await new_enemy(at(2, 4))
	enemy._cooldown = 100.0  # an attack it had started would go on
	await frames(5)
	moment(at(1, 4), ["stink"])
	await frames(40)
	check(enemy.global_position.x > at(2.8, 0).x, "enemies run from the stink (%.1f)" % (enemy.global_position.x / TILE))
	await shot("flavor_stink")


func _test_sticky() -> void:
	await ready(at(-10, 5), {})
	var first := await new_enemy(at(-2, 4))
	var second := still_enemy(at(2, 4))
	first.state = Enemy.State.CHASE
	first._cooldown = 100.0
	var spot := first.global_position
	moment(spot, ["sticky"], [first], Vector2.ZERO, "spread")
	await frames(20)
	await shot("flavor_sticky")
	check(first.global_position == spot and first.is_stuck(), "honey sticks it")
	check(second.is_stuck() and lost(second) == 5.0, "and flies to the nearest other one (%s)" % lost(second))
	await frames(80)
	check(first.global_position != spot, "until it wears off")
	# Nobody there: a blob to step in.
	await ready(at(-10, 5), {})
	moment(at(0, 4), ["sticky"])
	await frames(5)
	first = still_enemy(at(0, 4))
	await frames(5)
	check(first.is_stuck(), "or it waits on the floor")


func _test_pushes() -> void:
	await ready(at(-10, 5), {})
	var left := still_enemy(at(-1, 4))
	var right := still_enemy(at(1, 4))
	moment(at(0, 4), ["sneeze"])
	await frames(15)
	check(left.global_position.x < at(-2.5, 0).x and right.global_position.x > at(2.5, 0).x, "pepper blows them away (%.1f, %.1f)" % [left.global_position.x / TILE, right.global_position.x / TILE])
	check(lost(left) == 3.5 and lost(right) == 3.5, "and stings (%s, %s)" % [lost(left), lost(right)])
	left.global_position = at(-1, 4)
	await frames(2)
	var before := left.global_position
	moment(at(0, 4), ["sneeze"])
	await frames(15)
	check(left.global_position.distance_to(before) < 2.0 and lost(left) == 7.0, "the next one hurts, but doesn't send it off again so soon (%s)" % lost(left))


func _test_small_attacks() -> void:
	# A ring, but not at whoever was hit already.
	await ready(at(-10, 5), {})
	var hit := still_enemy(at(0, 4))
	var right := still_enemy(at(3, 4))
	moment(at(0, 4), ["ring"], [hit])
	await frames(3)
	check(get_nodes_in_group("flavor_shots").size() == 8, "eight shots (%d)" % get_nodes_in_group("flavor_shots").size())
	await frames(30)
	check(lost(hit) == 0.0 and lost(right) == 3.5, "onion sends out a ring (%s, %s)" % [lost(hit), lost(right)])
	# Digs past walls, up under someone else.
	await ready(at(-10, 5), {})
	hit = still_enemy(at(0, 4))
	var others := [still_enemy(at(4, 4)), still_enemy(at(6, 5)), still_enemy(at(-7, 3))]
	moment(at(0, 4), ["dig"], [hit])
	await frames(10)
	await shot("flavor_dig")
	await frames(20)
	check(lost(hit) == 0.0 and lost(others[0]) == 6.0 and lost(others[1]) == 6.0 and lost(others[2]) == 0.0, "carrot digs on to the nearest two")
	# Rolls through everyone in line, once each.
	await ready(at(-10, 5), {})
	others = [still_enemy(at(1, 4)), still_enemy(at(3, 4)), still_enemy(at(5, 4)), still_enemy(at(9, 4))]
	moment(at(-1, 4), ["roll"], [], Vector2.RIGHT)
	await frames(12)
	await shot("flavor_roll")
	await frames(50)
	check(others.map(lost) == [5.0, 5.0, 5.0, 0.0], "tomato rolls on through everyone for 7 tiles (%s)" % [others.map(lost)])


func _test_strings() -> void:
	await ready(at(-10, 5), {})
	var enemies := [still_enemy(at(0, 4)), still_enemy(at(3, 4)), still_enemy(at(-3, 4.6)), still_enemy(at(5, 6))]
	moment(at(0, 4), ["strings"], [enemies[0]])
	await frames(3)
	await shot("flavor_strings")
	enemies[0].take_hit(Hit.new(20.0))
	check(enemies.map(lost) == [20.0, 10.0, 10.0, 0.0], "tied enemies share damage, once (%s)" % [enemies.map(lost)])
	moment(at(0, 4), ["strings"], [enemies[0]])
	await frames(2)
	check(get_nodes_in_group(Strings.STRINGS).size() == 1, "tying them again only makes it last longer")
	enemies[1].vitals.health = 1.0
	enemies[0].take_hit(Hit.new(20.0))
	await frames(5)
	check(not is_instance_valid(enemies[1]) and lost(enemies[2]) == 20.0, "it can kill, and the rest stay tied (%s, %s)" % [is_instance_valid(enemies[1]), lost(enemies[2])])
	await frames(260)
	enemies[0].take_hit(Hit.new(20.0))
	check(lost(enemies[2]) == 20.0, "then it breaks")


func _test_whirlpool() -> void:
	await ready(at(-10, 5), {})
	var around := [still_enemy(at(-1.7, 4)), still_enemy(at(1.7, 4)), still_enemy(at(0, 5.6))]
	var far := still_enemy(at(5, 4))
	moment(at(0, 4), ["whirlpool"])
	await frames(35)
	await shot("flavor_whirlpool")
	check(around.all(func(enemy: Enemy) -> bool: return enemy.global_position.distance_to(at(0, 4)) < 1.0 * TILE), "calamari pulls everyone in (%s)" % [around.map(func(enemy: Enemy) -> float: return enemy.global_position.distance_to(at(0, 4)) / TILE)])
	check(far.global_position == at(5, 4), "if they're near")


func _test_tipsy() -> void:
	await ready(at(-10, 5), {})
	var enemy := await new_enemy(at(0, 4))
	var other := still_enemy(at(3, 4))
	enemy._cooldown = 100.0
	await frames(3)
	moment(enemy.global_position, ["tipsy"], [enemy])
	await frames(20)
	await shot("flavor_tipsy")
	check(enemy.is_tipsy() and not other.is_tipsy(), "wine makes it tipsy")
	await frames(50)
	check(lost(other) >= 6.0, "so it bumps into others (%s)" % lost(other))
	await frames(100)
	check(not enemy.is_tipsy() and enemy.sprite.skew == 0.0, "until it sobers up")


func _test_jet() -> void:
	await ready(at(-6, 4), {"main_dish/spice/0": "coffee:2"})
	var near := still_enemy(at(-3, 4))
	var far := still_enemy(at(-2, 4.4))
	var beyond := still_enemy(at(4, 4))
	acted.clear()
	await aim_at(near)
	await click(MOUSE_BUTTON_LEFT)
	await frames(18)
	await shot("form_jet")
	check(get_nodes_in_group("jets/main_dish").size() == 1, "coffee adds a jet")
	await frames(30)
	check(lost(near) > 12.0 and lost(far) > 0.0 and lost(beyond) == 0.0, "that goes through everyone in reach (%s, %s, %s)" % [lost(near), lost(far), lost(beyond)])
	check(get_nodes_in_group("jets/main_dish").is_empty(), "and ends")


func _test_spines() -> void:
	await ready(at(-10, 5), {})
	var enemy := still_enemy(at(0, 4))
	var other := still_enemy(at(1.2, 4))
	for i in 2:
		moment(at(-0.8, 4), ["spines"], [enemy])
		await frames(2)
	check(lost(enemy) == 0.0, "two spines only stick")
	await shot("flavor_spines")
	moment(at(-0.8, 4), ["spines"], [enemy])
	await frames(2)
	check(lost(enemy) == 12.0 and lost(other) == 12.0, "the third bursts, and hurts others too (%s, %s)" % [lost(enemy), lost(other)])
	moment(at(-0.8, 4), ["spines"], [enemy])
	await frames(320)
	check(enemy.get_children().filter(func(node: Node) -> bool: return node.get_script() == preload("res://scripts/game/spines.gd")).is_empty(), "they fall off after a while")


func _test_doughballs() -> void:
	await ready(at(-10, 5), {})
	var enemy := still_enemy(at(4, 4))
	moment(at(0, 4), ["doughballs"])
	await frames(20)
	await shot("flavor_doughballs")
	check(get_nodes_in_group("doughballs").size() >= 1 and lost(enemy) == 0.0, "bread sends out balls of dough")
	await frames(60)
	check(is_equal_approx(lost(enemy), 9.0) and get_nodes_in_group("doughballs").is_empty(), "joined or not, two hit as hard (%s)" % lost(enemy))


func _test_frost() -> void:
	await ready(at(-10, 5), {})
	var near := still_enemy(at(0, 4))
	var far := still_enemy(at(5, 4))
	moment(at(0, 4), ["frost"])
	await frames(3)
	await shot("flavor_frost")
	check(near.vitals.stacks("chill") == 3 and far.vitals.stacks("chill") == 0 and is_equal_approx(near._pace(), 0.7), "ice chills everyone near (%d)" % near.vitals.stacks("chill"))
	moment(at(0, 4), ["frost"])
	await frames(5)
	check(near.is_frozen() and near.vitals.stacks("chill") == 0, "enough of it freezes them")
	await shot("frozen")
	near.asleep = 0.0
	near.state = Enemy.State.CHASE
	var before := near.global_position
	await frames(50)
	check(near.global_position == before, "solid")
	for i in 3:
		moment(at(0, 4), ["frost"])
	await frames(40)
	check(not near.is_frozen() and near.vitals.stacks("chill") == 5, "but not twice in a row")
	var boss := await new_enemy(at(0, 4), "calamari")
	boss.asleep = 100.0
	for i in 3:
		moment(at(0, 4), ["frost"])
	await frames(5)
	check(not boss.is_frozen() and is_equal_approx(boss._pace(), 0.75), "minibosses only slow down")


func _test_ball() -> void:
	await ready(at(-6, 4), {"main_dish/carb/0": "date:2"})
	var near := still_enemy(at(-3, 4))
	var far := still_enemy(at(-1, 4))
	acted.clear()
	await aim_at(near)
	await click(MOUSE_BUTTON_LEFT)
	await frames(18)
	await shot("form_ball")
	check(get_nodes_in_group("balls/main_dish").size() == 1, "an attack rolls a ball")
	await frames(70)
	check(lost(near) > 12.0 and lost(far) > 5.0, "through everyone (%s, %s)" % [lost(near), lost(far)])
	check(get_nodes_in_group("balls/main_dish").is_empty(), "then it breaks")


func _test_beat() -> void:
	await ready(at(-6, 4), {"main_dish/protein/0": "drumstick:2"})
	main.player.attacks.beats.clear()
	var enemy := still_enemy(at(-2, 4))
	var beside := still_enemy(at(-2, 5.3))
	for i in 3:
		check(lost(beside) == 0.0, "nothing on hit %d" % i)
		await aim_at(enemy)
		await click(MOUSE_BUTTON_LEFT)
		await frames(45)
	await shot("form_beat")
	check(is_equal_approx(lost(beside), 8.0), "every third hit drums (%s)" % lost(beside))


func _test_line() -> void:
	await ready(at(0, 2), {"main_dish/protein/0": "almond:2"})
	main.player.attacks.ends.clear()
	acted.clear()
	var left := still_enemy(at(-3, 4))
	var middle := still_enemy(at(0, 4))
	var right := still_enemy(at(3, 4))
	for enemy: Enemy in [left, right]:
		check(lost(middle) == 0.0, "one hit only starts a line")
		await aim_at(enemy)
		await click(MOUSE_BUTTON_LEFT)
		await frames(30)
		if enemy == left:
			await frames(15)
	check(lost(middle) > 5.0, "the second joins them up (%s)" % lost(middle))
	main.player.attacks._join("main_dish", at(-4, 4), 10.0)
	main.player.attacks._join("main_dish", at(4, 4), 10.0)
	await frames(3)
	await shot("form_line")


func _test_cherry() -> void:
	await ready(at(-6, 4), {"main_dish/carb/0": "queens_cherry:2"})
	var weak := still_enemy(at(-2, 4))
	var strong := still_enemy(at(1, 5))
	weak.vitals.health = 60.0
	await aim_at(weak)
	await click(MOUSE_BUTTON_LEFT)
	await frames(25)
	await shot("form_cherry")
	check(lost(strong) == 0.0, "a cherry takes a moment")
	await frames(40)
	check(lost(strong) > 8.0, "and falls on the healthiest (%s)" % lost(strong))


func _test_bakery() -> void:
	# Ginger
	await ready(at(0, 4), {})
	var enemy := still_enemy(at(-3, 4))
	moment(at(3, 4), ["mirror"])
	await frames(3)
	await shot("flavor_mirror")
	check(is_equal_approx(lost(enemy), 6.0), "ginger hits on your other side (%s)" % lost(enemy))
	# Sugar
	await ready(at(0, 4), {})
	moment(at(3, 4), ["rush"])
	check(main.player.rush_left > 0.5, "sugar makes you faster")
	var from := main.player.global_position.x
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	var walked := main.player.global_position.x - from
	check(walked > Data.pixels(main.run.stat("move_speed")) * 0.5 * 1.25, "by a third (%.0f)" % walked)
	await frames(120)
	check(main.player.rush_left == 0.0, "for a moment")
	# Strawberry
	await ready(at(0, 4), {})
	moment(at(3, 4), ["frosting"])
	check(get_nodes_in_group("treats/main_dish").is_empty(), "no frosting without a fight")
	still_enemy(at(-10, -6))
	moment(at(3, 4), ["frosting"])
	moment(at(3, 4), ["frosting"])
	check(get_nodes_in_group("treats/main_dish").size() == 1, "one at a time")
	await frames(15)
	await shot("flavor_frosting")
	main.player.vitals.health = 50.0
	main.player.global_position = at(3, 4)
	await frames(5)
	check(main.player.vitals.health > 50.0 and main.player.vitals.health <= 54.0, "it heals you (%s)" % main.player.vitals.health)
	moment(at(3, 4), ["frosting"])
	check(get_nodes_in_group("treats/main_dish").size() == 1, "and there's no other right away")
	# Flour
	await ready(at(-10, 5), {})
	enemy = still_enemy(at(0.8, 4))
	moment(at(0, 4), ["dust"])
	main.player.attacks.flavors.blow_up_dust(at(0, 4))
	check(lost(enemy) == 0.0, "flour has to settle")
	await frames(25)
	await shot("flavor_dust")
	main.player.attacks.flavors.blow_up_dust(at(5, 4))
	check(lost(enemy) == 0.0, "and be hit")
	main.player.attacks.flavors.blow_up_dust(at(0, 4))
	check(is_equal_approx(lost(enemy), 9.0), "then it blows up (%s)" % lost(enemy))


func _test_desert() -> void:
	# Prickly Pear
	await ready(at(-10, 5), {})
	var enemy := still_enemy(at(0, 4))
	moment(at(0, 4), ["cactus"])
	await frames(15)
	await shot("flavor_cactus")
	check(lost(enemy) >= 4.0 and enemy.global_position != at(0, 4), "cacti prick and push (%s)" % lost(enemy))
	# Paprika
	await ready(at(-10, 5), {})
	enemy = still_enemy(at(0, 4))
	moment(at(0, 4), ["sting"], [enemy])
	await frames(60)
	check(lost(enemy) == 0.0, "a sting waits")
	enemy.global_position = at(6, 2)
	await frames(70)
	check(is_equal_approx(lost(enemy), 10.0), "then hurts, wherever they are (%s)" % lost(enemy))
	# Curry
	await ready(at(-10, 5), {})
	enemy = still_enemy(at(0, 4))
	moment(at(-0.5, 4), ["twister"], [], Vector2.RIGHT)
	await frames(40)
	await shot("flavor_twister")
	await frames(60)
	check(enemy.global_position.x > at(3, 0).x and lost(enemy) >= 5.0, "a twister takes them along (%.1f, %s)" % [enemy.global_position.x / TILE, lost(enemy)])
	check(get_nodes_in_group("whirls").is_empty(), "for a while")
	# Cobra Pepper
	await ready(at(-10, 5), {})
	enemy = still_enemy(at(1.3, 4))
	moment(at(0, 4), ["coil"])
	await frames(12)
	await shot("flavor_coil")
	check(lost(enemy) == 0.0, "a coil closes first")
	await frames(30)
	check(lost(enemy) >= 3.5 and enemy.vitals.stacks("fire") == 1 and enemy.global_position.distance_to(at(0, 4)) < 0.9 * TILE, "then burns and gathers them (%s)" % lost(enemy))


func _test_feast() -> void:
	await ready(at(-6, 4), {"main_dish/spice/0": "saffron:2", "main_dish/spice/1": "chili:2"})
	var enemy := still_enemy(at(-2, 4))
	enemy.vitals.health = 1.0
	main.player.vitals.health = 50.0
	acted.clear()
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(25)
	await shot("feast")
	check(main.player.vitals.health == 53.0, "a kill heals (%s)" % main.player.vitals.health)
	check(acted == (["feast"] as Array[String]) and get_nodes_in_group("patches").size() == 1, "and passes on the flavor (%s)" % [acted])


func _test_echo() -> void:
	await ready(at(-10, 5), {})
	var enemy := still_enemy(at(3, 4))
	moment(at(0, 4), ["ring", "echo"])
	await frames(80)
	check(is_equal_approx(lost(enemy), 3.5 * 3), "salt repeats everything twice at Choice (%s)" % lost(enemy))
	await ready(at(-10, 5), {})
	enemy = still_enemy(at(0, 4))
	moment(at(0, 4), ["echo"], [enemy])
	enemy.vitals.health = 2.0
	await frames(60)
	check(not is_instance_valid(enemy), "and hits a bit by itself")
	await frames(30)


func _test_specials() -> void:
	# Sticky Shell
	await ready(at(-10, 5), {})
	var first := still_enemy(at(-1, 4))
	var second := still_enemy(at(4, 4))
	moment(at(-1, 4), ["sticky"], [first])
	await frames(40)
	check(second.global_position.x < at(1.5, 0).x and second.is_stuck(), "sticky shell pulls in the next one (%.1f)" % (second.global_position.x / TILE))
	# Popcorn
	await ready(at(-10, 5), {})
	cook("main_dish", ["burst"], ["butter"])
	first = still_enemy(at(0, 4))
	# Beyond the explosion, and so that kernels in any five directions reach at least one.
	var around := []
	for i in 5:
		var spot := Vector2.from_angle(deg_to_rad(87.0 * i)) * 2.75
		around.append(still_enemy(at(spot.x, 4 + spot.y)))
	main.player.attacks.strike("main_dish", Hit.new(1000.0), first, 0)
	await frames(18)
	await shot("special_popcorn")
	check(get_nodes_in_group("shots").size() >= 6, "five kernels fly out")
	await frames(60)
	check(around.any(func(enemy: Enemy) -> bool: return lost(enemy) >= 16.0), "and pop (%s)" % [around.map(lost)])
	# Crab Melt
	await ready(at(-10, 5), {})
	first = still_enemy(at(0, 4))
	around = [still_enemy(at(4, 3)), still_enemy(at(-4, 3))]
	moment(at(0, 4), ["strings"], [first], Vector2.RIGHT, "claws")
	await frames(20)
	await shot("special_crab_melt")
	check(around.all(func(enemy: Enemy) -> bool: return enemy.global_position.distance_to(at(0, 4)) < 2.0 * TILE), "crab melt makes a pile")
	# Deviled Egg
	await ready(at(-10, 5), {})
	first = still_enemy(at(3, 4))
	for i in 3:
		moment(at(0, 4), ["fire_patch"], [], Vector2.ZERO, "eggs")
	check(get_nodes_in_group(Imp.IMPS).size() == 2, "at most two imps")
	await frames(45)
	await shot("special_deviled_egg")
	check(lost(first) >= 10.0 and first.vitals.stacks("fire") == 1, "they fight for you (%s)" % lost(first))
	await frames(340)
	check(get_nodes_in_group(Imp.IMPS).is_empty(), "for a while")
	# Stink Garden
	await ready(at(-10, 5), {})
	around = [still_enemy(at(-2, 4)), still_enemy(at(2.5, 4))]
	moment(at(0, 4), ["stink"], [], Vector2.ZERO, "puffballs")
	await frames(20)
	check(around.all(func(enemy: Enemy) -> bool: return lost(enemy) == 6.0) and around[0].global_position.distance_to(around[1].global_position) < 1.6 * TILE, "stink garden throws them together (%s)" % [around.map(lost)])
	# Chowder
	await ready(at(-10, 5), {})
	first = still_enemy(at(0, 4))
	second = still_enemy(at(2.6, 4))
	moment(at(0, 4), ["poison_trail"], [], Vector2.ZERO, "ricochet", ["burst"])
	await frames(5)
	check(first.vitals.stacks("poison") >= 1 and lost(second) == 0.0, "poisoned, but never hit by an attack")
	first.vitals.health = 0.5
	await frames(12)
	await shot("special_chowder")
	await frames(40)
	check(not is_instance_valid(first) and lost(second) >= 20.0, "chowder makes it explode (%s)" % lost(second))


func _test_dash_and_steps() -> void:
	await ready(at(-6, 4), {"dessert/base/0": "egg:2", "dessert/garnish/0": "chili:2"})
	acted.clear()
	await dash(KEY_D)
	check(acted == (["dash"] as Array[String]) and get_nodes_in_group("patches").size() == 1, "chili leaves fire where you dash (%s)" % [acted])
	await frames(250)
	check(acted == (["dash", "ghost"] as Array[String]), "and again where the ghost fades (%s)" % [acted])
	# Every flavor as you walk, each in its own time.
	for flavor: String in Data.twists.flavors:
		if flavor == "dash_shot":
			continue
		await ready(at(-8, 4), {})
		cook("side", [], [flavor])
		still_enemy(at(-4, 5))
		acted.clear()
		key(KEY_D, true)
		await frames(60)
		key(KEY_D, false)
		if flavor == "fire_patch":
			await shot("flavor_steps")
		var gap: float = Data.twists.flavors[flavor].step_gap
		check(absf(acted.size() - 1000.0 * main.run.stat("move_speed") / 600.0 * 0.6 / gap) <= 2.0, "%s every %d (%d times)" % [flavor, gap, acted.size()])


## A real attack with every form and flavor. One that works shows something or hurts someone.
func _test_every_pair() -> void:
	var count := 0
	for form: String in Data.twists.forms:
		if form == "ghost":
			continue
		for flavor: String in Data.twists.flavors:
			if flavor == "dash_shot":
				continue
			count += 1
			await _attack_with(form, [flavor], "main_dish", MOUSE_BUTTON_LEFT)
			check(form in acted, "%s with %s had its moment (%s)" % [form, flavor, acted])
	check(count == 325, "325 pairs (%d)" % count)


## Every form with all flavors at once, so every pair is tried with every weapon.
func _test_every_weapon() -> void:
	var all: Array = Data.twists.flavors.keys().filter(func(id: String) -> bool: return id != "dash_shot")
	for form: String in Data.twists.forms:
		if form == "ghost":
			continue
		for weapon: String in SECONDARIES:
			main.run.hold(weapon)
			await _attack_with(form, all, "appetizer", MOUSE_BUTTON_RIGHT)
			check(form in acted, "%s with %s (%s)" % [form, weapon, acted])
		for chef: String in ["portobello", "enoki"]:
			await _attack_with(form, all, "main_dish", MOUSE_BUTTON_LEFT, chef)
			check(form in acted, "%s with %s (%s)" % [form, chef, acted])
	main.run.hold(main.run.home_secondary)


## Those of primary weapons that you find, also from a ghost.
func _test_every_head() -> void:
	var all: Array = Data.twists.flavors.keys().filter(func(id: String) -> bool: return id != "dash_shot")
	for chef: String in Data.chefs:
		for head: String in Data.heads(chef).slice(1):
			main.run.builds[chef] = {"head": head}
			for form: String in Data.twists.forms:
				await _attack_with(form, all, "main_dish", MOUSE_BUTTON_LEFT, chef)
				check(main.run.weapon_id("main_dish") == head, "attacks with " + head)
				check(form == "ghost" or form in acted, "%s with %s (%s)" % [form, head, acted])
	main.run.builds.clear()


func _attack_with(form: String, flavors: Array, dish: String, which: MouseButton, chef: String = "button") -> void:
	await clear_enemy()
	main._clear_shots()
	main.run.cooking.clear_meal()
	main.run.choose_chef(chef)
	main.player.global_position = at(-4, 4)
	main.player._secondary_wait = 0.0
	main.player._reload = 0.0
	main.player._lid = null
	cook(dish, [form], flavors)
	await frames(2)
	var target := still_enemy(at(-2.7, 4))
	still_enemy(at(-4.3, 5.3))  # only a side hit reaches it
	still_enemy(at(-1.5, 5.3))
	if not main.run.builds.is_empty():  # some are so wide that the main hit reaches those
		still_enemy(at(-4, 6.6))
		still_enemy(at(0.4, 4))
	if form in ["burst", "feast"]:
		target.vitals.health = 1.0
	acted.clear()
	main.player.attacks.beats[dish] = 2
	main.player.attacks.ends[dish] = {"spot": at(-1.5, 5.3), "frame": Engine.get_physics_frames()}
	await aim_at(target)
	await click(which)
	for i in 75:
		if form in acted:
			break
		var puffballs := get_nodes_in_group("puffballs/" + dish)
		if i > 45 and not puffballs.is_empty() and is_instance_valid(target):
			target.global_position = puffballs[0].global_position  # someone has to step on it
		await frames(1)
	await frames(12)


## All of them, with ghosts, in a full room. Nothing may break or slow to a crawl.
func _test_everything() -> void:
	var all := {"main_dish/protein/0": "clam:3", "main_dish/carb/0": "peas:3", "main_dish/topping/0": "onion:3", "main_dish/spice/0": "salt:3", "main_dish/spice/1": "chili:3", "main_dish/extra/0": "cheese:3",
		"appetizer/protein/0": "mushroom:3", "appetizer/topping/0": "honey:3", "dessert/base/0": "egg:3", "dessert/garnish/0": "pepper:3", "side/spice/0": "chili:3"}
	for chef: String in ["button", "portobello", "enoki"]:
		await ready(at(0, 4), all, chef)
		main.run.cooking._active.main_dish.forms["burst"] = 3
		main.run.cooking._active.main_dish.forms["claws"] = 3
		for i in 12:
			main.room.spawn_enemy(["tomato", "onion", "crab", "popcorn", "pea_pod", "garlic", "egg", "clam", "carrot", "chili", "rat", "pea"][i], at(-9 + i * 1.6, -5) - main.room.position, 3.0)
		for i in 5:
			main.room.spawn_enemy(["lemon", "kettle", "pufferfish", "honey", "dough"][i], at(-6 + i * 3, -2.5) - main.room.position, 3.0)
		await point_at(screen(at(0, -4)))
		await button(true)
		await button(true, MOUSE_BUTTON_RIGHT)
		var most := 0
		var started := Time.get_ticks_usec()
		for i in 20:
			main.player.vitals.heal(1000.0)
			main.player._hurt_safe = 1.0
			await dash([KEY_A, KEY_D][i % 2])
			if i == 6:
				await shot("twist_everything_" + chef)
			most = maxi(most, get_nodes_in_group("shots").size())
		var each := (Time.get_ticks_usec() - started) / 1000.0 / (20 * 16)
		await button(false)
		await button(false, MOUSE_BUTTON_RIGHT)
		print("%s: up to %d shots and effects, %.1f ms a frame" % [chef, most, each])
		check(most > 20, "a lot is going on")
	main.run.cooking.clear_meal()
	main.run.choose_chef("button")
