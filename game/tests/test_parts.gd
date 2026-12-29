extends "res://tests/scene_test.gd"
## Heads, handles and tempers for primary weapons, where they come from, and the grindstone. Must
## print PARTS OK. "-- --part=" heads, forged (handles and tempers) or rest does a part of it.

const Data := preload("res://scripts/core/data.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Room := preload("res://scripts/game/room.gd")
const Feel := preload("res://scripts/game/feel.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Spore := preload("res://scripts/core/spore.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")

const MAIN := "main_dish"

var save := ""


func _run() -> void:
	var part := "all"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	save = "user://test_parts_%s_%d.json" % [part, OS.get_process_id()]
	DirAccess.remove_absolute(save)
	await start_game(save)
	Feel.on = shots != ""
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	await frames(3)
	if part in ["all", "heads"]:
		await _test_ladles()
		await _test_pans()
		await _test_knives()
		await _test_repeats()
	if part in ["all", "forged"]:
		await _test_handles()
		await _test_tempers()
		await _test_arcane()
	if part in ["all", "rest"]:
		_test_rules()
		await _test_grindstone()
		await _test_drops()
	DirAccess.remove_absolute(save)
	finish("PARTS")


## An empty room, no meal, and a weapon put together.
func with(chef: String, head: String, handle: String = "worn", temper: String = "none") -> void:
	await clear_enemy()
	main._clear_shots()
	main.run.cooking.clear_meal()
	main.run.choose_chef(chef)
	main.run.builds[chef] = {"head": head, "handle": handle, "temper": temper}
	var player := main.player
	player.global_position = at(-6, 0)
	player._reload = 0.0
	player._fill = -1.0
	player._leads = 0.0
	player._slowed = 0.0
	player.dodge_wait = 0.0
	player.vitals.heal(1000.0)
	await point_at(screen(at(2, 0)))
	await frames(2)


## Too tough to die, and it does nothing.
func sandbag(x: float, y: float = 0.0, kind: String = "tomato") -> Enemy:
	var enemy := add_enemy(kind, at(x, y))
	enemy.asleep = 1000.0
	enemy.vitals.max_health = 100000.0
	enemy.vitals.health = 100000.0
	return enemy


## Holds the button this long, and waits until everything has landed.
func hold(count: int, wait: int = 50) -> void:
	await button(true)
	await frames(count)
	await button(false)
	await frames(wait)


func mine() -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return node is Shot and not node.is_at_player() and not node.is_queued_for_deletion())


func near(a: float, b: float, by: float = 0.5) -> bool:
	return absf(a - b) <= by


func _test_ladles() -> void:
	var base: float = main.run.stat("attack_damage")
	await with("button", "slotted_ladle")
	var close := sandbag(-5)
	await click(MOUSE_BUTTON_LEFT)
	await frames(1)
	await frames(40)
	check(near(lost(close), base * 0.42 * 3), "three streams hit one that is close (%s)" % lost(close))
	await with("button", "slotted_ladle")
	var side: Array[Enemy] = [sandbag(-2, 0), sandbag(-2.1, 0.95), sandbag(-2.1, -0.95)]
	await click(MOUSE_BUTTON_LEFT)
	await frames(40)
	check(side.all(func(one: Enemy) -> bool: return near(lost(one), base * 0.42)), "and three next to each other further away (%s)" % [side.map(lost)])

	await with("button", "deep_ladle")
	var target := sandbag(-2)
	var beside := sandbag(-2, 0.9)
	await hold(2)
	var tapped := lost(target)
	check(tapped > 0.0 and tapped < base, "a tap is a small one (%s)" % tapped)
	await with("button", "deep_ladle")
	target = sandbag(-2)
	beside = sandbag(-2, 0.9)
	await button(true)
	await frames(50)
	check(main.player.is_filling() and mine().is_empty(), "it fills up while you hold")
	await shot("deep_ladle")
	await frames(20)
	await button(false)
	await frames(2)
	check(mine().size() == 1 and mine()[0].radius > 12.0, "and lets one huge glob go")
	await frames(45)
	check(near(lost(target), base * 3.3), "that hits hard (%s)" % lost(target))
	check(near(lost(beside), base * 3.3), "and splashes on others (%s)" % lost(beside))

	await with("button", "gravy_ladle")
	target = sandbag(-2)
	var way := sandbag(-4)  # right in between
	await point_at(screen(at(-2, 0)))
	await click(MOUSE_BUTTON_LEFT)
	var aside := 0.0
	for i in 40:
		for one in mine():
			aside = maxf(aside, absf(one.global_position.y - at(0, 0).y))
		await frames(1)
	check(aside > TILE * 0.8 and lost(way) == 0.0 and lost(target) > 0.0, "gravy goes around one to the one you point at (%s, %s, %s)" % [aside, lost(way), lost(target)])


func _test_pans() -> void:
	var base: float = main.run.stat("attack_damage")
	await with("portobello", "griddle")
	var side := sandbag(-6, 1.9)
	var front := sandbag(-4)
	var before := front.global_position
	await click(MOUSE_BUTTON_LEFT)
	await frames(12)
	check(near(lost(side), base * 2) and near(lost(front), base * 2), "a griddle hits all around the front (%s, %s)" % [lost(side), lost(front)])
	check(front.global_position.distance_to(before) < 2.0, "without a push")

	await with("portobello", "skillet")
	var far := sandbag(-1.4)
	await point_at(screen(at(-1.4, 0)))
	await button(true)
	await frames(60)
	check(main.player.is_filling() and lost(far) == 0.0, "winds up while you hold")
	await button(false)
	await frames(8)
	check(main.player._leap_left > 0.0 and main.player.sprite.position.y < -5.0, "then it leaps")
	await shot("skillet")
	await frames(20)
	check(main.player.global_position.distance_to(at(-1.4, 0)) < TILE * 1.2, "to where you point (%s)" % [main.player.global_position - at(0, 0)])
	check(near(lost(far), base * 3.7), "and slams it down (%s)" % lost(far))
	await with("portobello", "skillet")
	far = sandbag(-4.6)
	await hold(1, 30)
	check(lost(far) > 0.0 and lost(far) < base * 1.6, "a tap is a small hop (%s)" % lost(far))

	await with("portobello", "wok")
	var thrower := sandbag(1)
	var bad: Shot = SHOT_SCENE.instantiate()
	bad.setup(thrower, Vector2.LEFT, Hit.new(10.0), 900, 1500, 2)
	main.room.add_child(bad)
	bad.global_position = at(-3.5, 0) + Vector2(0, -12)
	var health := main.player.vitals.health
	await frames(3)
	await click(MOUSE_BUTTON_LEFT)
	await frames(1)
	await shot("wok")
	await frames(50)
	check(main.player.vitals.health == health and near(lost(thrower), base * 1.2), "a wok throws a shot back (%s)" % lost(thrower))


func _test_knives() -> void:
	var base: float = main.run.stat("attack_damage")
	await with("enoki", "cleaver")
	var target := sandbag(-3)
	await button(true)
	await frames(12)
	check(is_instance_valid(main.player._blade) and not main.player.held.visible, "there is only one cleaver")
	var first: Node2D = main.player._blade
	await frames(2)
	check(main.player._blade == first, "so holding doesn't throw another")
	await shot("cleaver")
	await button(false)
	await frames(70)
	check(near(lost(target), base * 1.6), "it hits on the way there and back (%s)" % lost(target))
	check(not is_instance_valid(main.player._blade), "and is back")

	await with("enoki", "skewers")
	var row: Array[Enemy] = [sandbag(-4), sandbag(-2.5), sandbag(-1)]
	await click(MOUSE_BUTTON_LEFT)
	await frames(40)
	check(row.all(func(one: Enemy) -> bool: return near(lost(one), base * 0.72)), "a skewer goes through everyone (%s)" % [row.map(lost)])

	await with("enoki", "knife_fan")
	var close := sandbag(-5.1)
	await click(MOUSE_BUTTON_LEFT)
	await frames(25)
	check(near(lost(close), base * 0.32 * 5), "all five hit one that is close (%s)" % lost(close))
	await with("enoki", "knife_fan")
	var away := sandbag(-1.5)
	await click(MOUSE_BUTTON_LEFT)
	await frames(25)
	check(lost(away) == 0.0, "and none get far (%s)" % lost(away))


## Echoes, dash shots and what passives repeat are as strong as the attack was.
func _test_repeats() -> void:
	await with("button", "deep_ladle")
	main.run.paths.button = ["encore"] as Array[String]
	main.run._grow()
	var target := sandbag(-2)
	await hold(2, 90)
	var weak := lost(target)
	check(weak < main.run.stat("attack_damage") * 1.5, "what follows a tap is weak as well (%s)" % weak)
	main.run.forget_all()


func _test_handles() -> void:
	var base: float = main.run.stat("attack_damage")
	await with("enoki", "knife_fan", "long")
	var away := sandbag(-2.2)
	await click(MOUSE_BUTTON_LEFT)
	await frames(25)
	check(lost(away) > 0.0, "a long handle reaches further")
	var slow: float = main.run.weapon(MAIN).interval
	main.run.builds.enoki.handle = "short"
	check(main.run.weapon(MAIN).interval < slow and main.run.weapon(MAIN).range < 320, "a short one is quicker, and closer")

	await with("button", "ladle", "heavy")
	var foe := sandbag(-3)
	foe.asleep = 0.0
	await click(MOUSE_BUTTON_LEFT)
	await frames(8)
	check(foe.is_stunned(), "a heavy one stuns")
	check(main.player._slowed > 0.0, "and slows you down")
	await frames(50)
	main.player._reload = 0.0
	foe.global_position = at(-3, 0)
	main.player.global_position = at(-6, 0)
	check(not foe.is_stunned(), "it wakes up again")
	await click(MOUSE_BUTTON_LEFT)
	await frames(8)
	check(not foe.is_stunned(), "and isn't stunned all the time")
	await with("button", "ladle", "heavy")
	key(KEY_W, true)
	await frames(12)
	var fast := main.player.velocity.length()
	main.player._slowed = 1.0
	await frames(12)
	check(main.player.velocity.length() < fast * 0.7, "walking is slower (%s, %s)" % [fast, main.player.velocity.length()])
	key(KEY_W, false)

	await with("button", "ladle", "balanced")
	var target := sandbag(-2)
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	check(near(lost(target), base), "no crit just like that (%s)" % lost(target))
	main.player._leads = 1.5
	main.player._reload = 0.0
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	check(near(lost(target), base * 3), "the first after a dash crits (%s)" % lost(target))
	main.player._reload = 0.0
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	check(near(lost(target), base * 4), "only the first (%s)" % lost(target))
	key(KEY_D, true)
	await frames(2)
	await tap(KEY_SPACE)
	key(KEY_D, false)
	check(main.player._leads > 0.0, "a dash is what does it")
	for head: String in ["skillet", "cleaver"]:
		await with("portobello" if head == "skillet" else "enoki", head, "balanced")
		target = sandbag(-4.5)
		await point_at(screen(at(-4.5, 0)))
		main.player._leads = 1.5
		await hold(60 if head == "skillet" else 1, 60)
		check(lost(target) >= base * Data.weapons[head].damage * 2.0 - 0.5, "also with a %s (%s)" % [head, lost(target)])


func _test_tempers() -> void:
	for temper: String in ["fire", "cold", "poison"]:
		await with("button", "ladle", "worn", temper)
		var target := sandbag(-3)
		await click(MOUSE_BUTTON_LEFT)
		await frames(14)
		check(Data.parts.tempers[temper].effect in target.vitals.active_effects(), "%s does its thing (%s)" % [temper, target.vitals.active_effects()])
	await with("button", "ladle", "worn", "lightning")
	var row: Array[Enemy] = [sandbag(-3), sandbag(-1.2), sandbag(0.6)]
	await click(MOUSE_BUTTON_LEFT)
	await frames(10)
	var base: float = main.run.stat("attack_damage")
	check(near(lost(row[1]), base * 0.35) and lost(row[2]) == 0.0, "lightning jumps to one more, and no further (%s)" % [row.map(lost)])
	main.run.builds.button.temper = "fire"
	check(main.run.attack_effects("appetizer").is_empty(), "secondaries have no temper")


func _test_arcane() -> void:
	for temper: String in ["none", "arcane"]:
		await with("button", "ladle", "worn", temper)
		var clam := sandbag(-3, 0, "clam")
		check(clam._blocks(Hit.new(1.0)), "a closed clam")
		await click(MOUSE_BUTTON_LEFT)
		await frames(14)
		var base: float = main.run.stat("attack_damage")
		check(near(lost(clam), 0.0 if temper == "none" else base * 0.5), "%s gets through a shell as it should (%s)" % [temper, lost(clam)])


func _test_rules() -> void:
	var run := RunState.new()
	check(not run.has_parts() and run.weapon_id(MAIN) == "ladle", "nothing yet")
	for chef: String in Data.chefs:
		check(Data.heads(chef).size() == 4, chef + " has four heads")
	run.find_part("head/wok")
	check(run.has_parts() and run.iron == 0 and not run.fit("head/wok"), "one for Portobello doesn't fit Button")
	run.find_part("head/wok")
	check(run.iron == 1 and run.parts.size() == 1, "a second one melts")
	check(not run.buy_part("head/deep_ladle"), "one iron isn't enough")
	run.iron = 5
	check(run.buy_part("head/deep_ladle") and run.iron == 2 and run.fit("head/deep_ladle"), "three is")
	check(not run.buy_part("head/deep_ladle") and not run.buy_part("temper/fire"), "not twice, and no tempers")
	check(run.buy_part("handle/long") and run.fit("handle/long") and run.iron == 0, "a handle is two")
	check(run.weapon(MAIN).range > Data.weapons.deep_ladle.range and Data.weapons.deep_ladle.range == 900, "and changes only yours")
	run.in_dungeon = true
	check(not run.fit("head/ladle"), "not in a dungeon")
	run.in_dungeon = false

	for kind: String in Data.parts.tempers:
		if kind == "none":
			continue
		var suited := Data.ingredients.keys().filter(func(id: String) -> bool: return RunState.suits(id, kind))
		check(suited.size() >= 2, "%s can be made of a few things (%s)" % [kind, suited])
		check(Data.spores.rolls.values().any(func(roll: Dictionary) -> bool: return roll.get("kind", "") == kind), kind + " has a percentage")
		var fits := RunState.new()
		fits.cooking.add(str(suited[0]) + ":3", 4)
		fits.cooking.add(str(suited[0]) + ":2", 9)
		var roll: String = Data.spores.rolls.keys().filter(func(id: String) -> bool: return Data.spores.rolls[id].get("kind", "") == kind)[0]
		var good := {"level": 6, "mods": ["twin"], "rolls": {roll: 20}}
		fits.spores.assign([{"level": 6, "mods": ["twin"], "rolls": {}}, good])
		check(fits.tempering_spores(kind).size() == 1, "only a Spore with it works")
		var items: Array[String] = []
		for i in 5:
			items.append(str(suited[0]) + ":3")
		check(not fits.make_temper(kind, items, good), "four aren't five")
		fits.cooking.add(str(suited[0]) + ":3")
		check(fits.make_temper(kind, items, good) and fits.has_part("temper/" + kind), "makes " + kind)
		check(fits.spores.size() == 1 and fits.cooking.count(str(suited[0]) + ":3") == 0 and fits.cooking.count(str(suited[0]) + ":2") == 9, "and uses up just that")
		check(not fits.make_temper(kind, items, good), "once")

	var path := save + ".rules"
	SaveFile.store(run, path, true)
	var again := RunState.new()
	SaveFile.restore(again, path)
	check(again.parts == run.parts and again.builds == run.builds and again.weapon_id(MAIN) == "deep_ladle", "saved (%s)" % again.builds)
	again.restore_parts(["head/nothing", 5, "head/pot_lid", "handle/short", "handle/short"], "x", {"button": {"head": "wok", "handle": "short", "temper": "fire"}, "nobody": 3})
	check(str(again.parts) == str(["handle/short"]) and again.iron == 0 and str(again.builds) == str({"button": {"handle": "short"}}), "a strange save does no harm (%s, %s)" % [again.parts, again.builds])
	again.restore_parts(null, null, null)
	check(again.parts.is_empty() and again.weapon_id(MAIN) == "ladle", "nor does an old one")
	DirAccess.remove_absolute(path)

	var rng := RandomNumberGenerator.new()
	var lucky := RunState.new()
	for i in 200:
		var part := lucky.roll_part(rng, "head")
		if part != "":
			lucky.find_part(part)
	check(lucky.parts.size() == 9, "in the end you find every head (%s)" % [lucky.parts])
	check(lucky.roll_part(rng, "head") == "", "and then none are left to drop")


func click_on(control: Control) -> void:
	var scroll := control.get_parent()
	while scroll != null and scroll is not ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		scroll.ensure_control_visible(control)
		await frames(2)
	await point_at(control.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)


func option(list: int, text: String) -> Button:
	for child in main.grindstone_menu.lists[list].get_children():
		if child is Button and text in child.text:
			return child
	check(false, "there is a button with " + text)
	return Button.new()


func _test_grindstone() -> void:
	var run := main.run
	run.choose_chef("button")
	run.builds.clear()
	run.parts.clear()
	run.iron = 0
	run.in_dungeon = false
	main.go_to_kitchen("")
	await frames(3)
	check(main.room.get_node_or_null("Grindstone") == null, "no grindstone before the first part")
	run.parts.assign(["head/gravy_ladle", "handle/heavy"])
	run.iron = 3
	run.cooking.stock.clear()
	var food: Array = Data.ingredients.keys().filter(func(id: String) -> bool: return RunState.suits(id, "fire"))
	for id: String in food.slice(0, 2):
		run.cooking.add(id + ":3", 3)
	run.spores.assign([{"level": 6, "mods": ["twin"], "rolls": {"scorching": 20}}, {"level": 5, "mods": ["twin"], "rolls": {}}])
	main.go_to_kitchen("")
	await frames(3)
	await shot("kitchen")
	main.player.global_position = main.room.get_node("Grindstone").global_position + Vector2(0, 26)
	await frames(6)
	check("grindstone" in main.prompt.text, "then it's there (%s)" % main.prompt.text)
	await tap(KEY_E)
	var menu := main.grindstone_menu
	check(menu.visible and paused, "E opens it")
	await shot("grindstone")
	await click_on(option(0, "Gravy Ladle"))
	await click_on(option(1, "Heavy"))
	check(run.weapon_id(MAIN) == "gravy_ladle" and run.fitted("handle") == "heavy", "a click fits a part (%s)" % run.builds)
	await click_on(option(0, "Deep Ladle, for 3 iron"))
	check(run.weapon_id(MAIN) == "deep_ladle" and run.iron == 0, "or buys one, and puts it on")
	check("???" in option(0, "???").text and option(0, "???").disabled, "what you can't have yet stays a secret")
	await click_on(option(2, "Make: Fire"))
	check(menu.making == "fire" and menu.make_button.disabled and menu.lists[1].get_child_count() == 1, "only the right Spore is there")
	for i in 3:
		await click_on(option(0, Data.item_name(str(food[0]) + ":3")))
	for i in 2:
		await click_on(option(0, Data.item_name(str(food[1]) + ":3")))
	check(menu.items.size() == 5, "picked five (%s)" % [menu.items])
	await click_on(menu.lists[1].get_child(0))
	await shot("grindstone_temper")
	await click_on(menu.make_button)
	check(run.has_part("temper/fire") and run.fitted("temper") == "fire" and run.spores.size() == 1 and menu.making == "", "makes the temper, and puts it on")
	await shot("grindstone_after")
	await tap(KEY_ESCAPE)
	check(not menu.visible and not paused, "Esc closes it")
	var again := RunState.new()
	SaveFile.restore(again, save)
	check(again.has_part("temper/fire") and again.weapon_id(MAIN) == "deep_ladle" and again.fitted("temper") == "fire", "saved at once")


## A dungeon, with the player in the first room of some kind. False if it has none.
func go(kind: FloorPlan.Kind, elite: bool = false) -> bool:
	main.run.in_dungeon = false
	main.run.bag.clear()
	main.go_to_kitchen("")
	await frames(2)
	main.run.start()
	var plan := main.plan
	var fitting := plan.dungeon_cells().filter(func(spot: Vector2i) -> bool: return plan.rooms[spot].kind == kind and plan.rooms[spot].elite == elite and spot != FloorPlan.ENTRANCE)
	if fitting.is_empty():
		return false
	var cell: Vector2i = fitting[0]
	var side: Vector2i = plan.rooms[cell].doors[0]
	main.here = cell + side
	main._start_plan(plan, cell)
	main.player.position = main.room.position + Vector2(side * (Room.HALF - Vector2i.ONE)) * TILE
	await frames(3)
	return true


func parts_here() -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return node is Room.PartPickup and not node.is_queued_for_deletion())


func beat_all() -> void:
	for i in 900:
		if main.room.enemies.is_empty():
			break
		var enemy: Enemy = main.room.enemies[0]
		enemy.asleep = 0.0
		main.player._hurt_safe = 1.0
		main.player.global_position = at(-18 if enemy.global_position.x > at(0, 0).x else 18, 0)
		enemy.take_hit(Hit.new(100000.0))
		await frames(1)
	await frames(2)


func _test_drops() -> void:
	var run := main.run
	run.parts.clear()
	run.builds.clear()
	run.iron = 0
	var percent: Array = [Data.parts.head_percent, Data.parts.handle_percent]
	Data.parts.head_percent = 100
	Data.parts.handle_percent = 100
	check(await go(FloorPlan.Kind.MINIBOSS), "a miniboss room")
	await beat_all()
	check(parts_here().size() == 1 and parts_here()[0].part.begins_with("head/"), "a miniboss leaves a head (%s)" % [parts_here()])
	await shot("part_drop")
	var part: String = parts_here()[0].part
	var room := main.room
	room.leave()
	check(room.info.drops.any(func(drop: Dictionary) -> bool: return drop.get("part", "") == part), "which stays there")
	room.process_mode = Node.PROCESS_MODE_INHERIT
	main.player.global_position = parts_here()[0].global_position
	await frames(4)
	check(run.has_part(part) and "grindstone" in main.message.text, "touching it is enough (%s)" % main.message.text)
	run.die(RandomNumberGenerator.new())
	check(run.has_part(part), "and dying doesn't lose it")
	if await go(FloorPlan.Kind.FIGHT, true):
		await beat_all()
		check(parts_here().size() == 1 and parts_here()[0].part.begins_with("handle/"), "an elite room leaves a handle (%s)" % [parts_here()])
	else:
		check(false, "an elite room")
	if await go(FloorPlan.Kind.FIGHT):
		await beat_all()
		check(parts_here().is_empty(), "regular rooms leave none")
	Data.parts.head_percent = percent[0]
	Data.parts.handle_percent = percent[1]
