extends "res://tests/scene_test.gd"
## The Mycelium, its screen, and what every modifier does in a real dungeon. Must print SPORES OK.

const Bolt := preload("res://scripts/game/bolt.gd")
const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Room := preload("res://scripts/game/room.gd")
const Spore := preload("res://scripts/core/spore.gd")
var SAVE := "user://test_spores_save_%d.json" % OS.get_process_id()


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	await _test_asleep()
	await _test_menu()
	await _test_going_in()
	await _test_twin()
	await _test_fights()
	await _test_volatile()
	await _test_uncharted()
	await _test_famine()
	await _test_restless()
	await _test_rewards()
	await _test_elements()
	await _test_high_levels()
	await _test_death()
	DirAccess.remove_absolute(SAVE)
	finish("SPORES")


func at_mycelium() -> void:
	main.player.global_position = main.room.get_node("Mycelium").global_position + Vector2(0, 34)
	await frames(2)


func click_on(control: Control) -> void:
	await point_at(control.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)


func labels(node: Node) -> String:
	var text := ""
	for child in node.get_children():
		text += (child.text + "\n" if child is Label or child is Button else "") + labels(child)
	return text


## A dungeon from that Spore, with the player in the first room of some kind.
func go(level: int, mods: Array, kind: FloorPlan.Kind, elite: bool = false) -> void:
	main.run.in_dungeon = false
	main.run.bag.clear()
	main.run.spore_bag.clear()
	main.run.planted = {"level": level, "mods": mods} if level > 0 else {}
	main.go_to_kitchen("")
	await frames(2)
	main.run.use_spore()
	main.run.start()
	var plan := main.plan
	var cell: Vector2i = plan.dungeon_cells().filter(func(spot: Vector2i) -> bool: return plan.rooms[spot].kind == kind and plan.rooms[spot].elite == elite and spot != FloorPlan.ENTRANCE)[0]
	main.here = cell - plan.rooms[cell].doors[0] * -1
	main._start_plan(plan, cell)
	var side: Vector2i = plan.rooms[cell].doors[0]
	main.player.position = main.room.position + Vector2(side * (Room.HALF - Vector2i.ONE)) * TILE
	await frames(3)


func hold_still() -> void:
	for enemy in main.room.enemies:
		enemy.asleep = 1000.0


func beat(enemy: Enemy) -> void:
	enemy.asleep = 0.0  # or a Clam never opens
	for i in 300:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			return
		main.player._hurt_safe = 1.0
		# From the other side, so nothing it drops is picked up right away.
		main.player.global_position = at(-18 if enemy.global_position.x > at(0, 0).x else 18, 0)
		enemy.take_hit(Hit.new(100000.0))
		await frames(1)


func beat_all() -> void:
	while not main.room.enemies.is_empty():
		await beat(main.room.enemies[0])


func spores_here(boss: bool = false) -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return "spore" in node and not node.is_queued_for_deletion() and Spore.is_boss(node.spore) == boss)


func _test_asleep() -> void:
	await at_mycelium()
	check("mushrooms" in main.prompt.text, "just some mushrooms at first (%s)" % main.prompt.text)
	await tap(KEY_E)
	check("asleep" in main.message.text and not main.mycelium_menu.visible, "fast asleep")
	await shot("mycelium_asleep")
	await go(0, [], FloorPlan.Kind.MINIBOSS)
	await beat_all()
	check(spores_here().is_empty(), "no Spores before the Critic is beaten")
	main.run.in_dungeon = false
	main._start_run()
	main.go_to_kitchen("")
	main._on_boss_beaten()
	main.run.in_dungeon = false
	check(main.run.spores.size() == 1 and main.run.spores[0].level == 1 and "Spore" in main.message.text, "beating him gives the first one")
	main._on_boss_beaten()
	check(main.run.spores.size() == 1, "only once")


func _test_menu() -> void:
	var run := main.run
	var menu := main.mycelium_menu
	run.cooking.add("fish:3", 4)
	run.cooking.add("ice:2", 1)
	run.spores.assign([{"level": 1, "mods": ["famine"]}, {"level": 5, "mods": ["twin", "caffeinated", "volatile"]}, {"level": 3, "mods": ["overgrown", "uncharted"]}])
	main.go_to_kitchen("")
	await at_mycelium()
	check("3 Spores" in main.prompt.text, "awake (%s)" % main.prompt.text)
	await tap(KEY_E)
	check(menu.visible and paused, "E opens it")
	await shot("mycelium_empty")
	check("Level 5" in menu.spore_list.get_child(0).text and "???" in menu.spore_list.get_child(0).text and not "Volatile" in labels(menu), "best first, with its secret")
	check(menu.food_list.get_child_count() == 0, "nothing to feed yet")
	var plan := main.plan
	await click_on(menu.spore_list.get_child(0))
	check(run.planted.level == 5 and run.spores.size() == 2 and "Two minibosses" in labels(menu) and not "Volatile" in labels(menu), "a click plants it")
	check(not "Ice" in labels(menu.food_list) and "Fish" in labels(menu.food_list), "rare ones can't be fed")
	var fish := menu.food_list.get_children().filter(func(button: Button) -> bool: return "Prime Fish" in button.text)[0] as Button
	await click_on(fish)
	check(run.fed == (["fish:3"] as Array[String]) or run.fed.size() == 1, "a click feeds it (%s)" % [run.fed])
	await shot("mycelium_planted")
	await click_on(menu.fed_row.get_child(0))
	check(run.fed.is_empty() and run.cooking.count("fish:3") == 4, "another takes it back")
	await tap(KEY_ESCAPE)
	check(not menu.visible and not paused and main.plan != plan and main.plan.rules.level == 5, "closing it grows a new dungeon")
	check("level 5" in main.message.text and "Planted: Level 5" in main.pack.text(), "and says so (%s)" % main.message.text)
	await frames(20)
	await shot("mycelium_glows")
	plan = main.plan
	await tap(KEY_E)
	await tap(KEY_E)
	check(main.plan == plan and not menu.visible, "nothing changed, nothing grows")
	await tap(KEY_E)
	await click_on(menu.planted_box.get_child(menu.planted_box.get_child_count() - 1))
	await tap(KEY_ESCAPE)
	check(run.planted.is_empty() and run.spores.size() == 3 and main.plan.spore.is_empty(), "digging it up brings the regular one back")


func _test_going_in() -> void:
	var run := main.run
	run.plant(run.spores.find({"level": 5, "mods": ["twin", "caffeinated", "volatile"]}))
	main.go_to_kitchen("")
	await frames(2)
	# The Critic doesn't use it up.
	main._face_boss()
	await frames(25)
	check(not run.planted.is_empty() and not "Level 5" in main.pack.text(), "facing the Critic keeps it planted")
	check(main.room.enemies[0].vitals.max_health == 5000.0, "and doesn't change him")
	main.player.vitals.health = 1.0
	main.player.take_hit(Hit.new(1000.0))
	await frames(120)
	check(main.plan.rules.level == 5, "still there after losing")
	main.player.position = main.room.position + Vector2(-18, 0) * TILE
	key(KEY_A, true)
	await frames(40)
	key(KEY_A, false)
	check(run.in_dungeon and run.planted.is_empty() and main.here == FloorPlan.ENTRANCE, "going in uses it up")
	check("The ??? was Volatile!" in main.message.text and "Level 5: Twin, Caffeinated, Volatile" in main.pack.text(), "and tells the secret (%s)" % main.message.text)
	await shot("spore_run")
	main.free()
	await start_game(SAVE)
	check(main.run.spores.size() == 2, "quitting then doesn't bring it back")


func _test_twin() -> void:
	await go(5, ["twin"], FloorPlan.Kind.MINIBOSS)
	var bosses := main.room.enemies.duplicate()
	check(bosses.size() == 2 and bosses[0]._stats != bosses[1]._stats, "two different minibosses")
	check(" and " in main.message.text and main.boss_bar.bosses.size() == 2, "both are announced")
	for boss: Enemy in bosses:
		check(absf(boss.vitals.max_health - boss._stats.stats.max_health * 1.5 * 0.7 * (1.0 + 0.1 * main.room.info.depth)) <= 0.51, "each a bit weaker")
		check(boss._damage == roundf(boss._stats.stats.attack_damage * (1.1 * main.room._damage_factor())), "level 5 hits harder")
		check(not main.room.is_solid(main.room.cell_at(boss.global_position)), "not in a wall")
	await frames(60)
	await shot("twin")
	await beat(bosses[0])
	await frames(2)
	check(not main.room.info.cleared and spores_here().is_empty() and main.boss_bar.bosses.size() == 1, "one down isn't enough")
	await beat_all()
	await frames(2)
	var items := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node).map(func(node: Node) -> String: return node.item.get_slice(":", 0))
	for boss: String in Room.lair_kinds(main.plan, main.room.info):
		check(Data.balance.enemies[boss].ingredient in items, "drops its ingredient: " + boss)
	check(items.filter(func(id: String) -> bool: return id in Data.rare()).size() == 2, "and at level 5 a rare one each (%s)" % [items])
	check(spores_here().size() == 1 and spores_here()[0].spore.level == 5, "and one Spore, no higher than 5")
	await shot("spore_drop")
	main.player.global_position = spores_here()[0].global_position
	await frames(4)
	check(main.run.spore_bag.size() == 1 and "Level 5" in main.message.text and "Spores: 1" in main.pack.text(), "to pick up (%s)" % main.message.text)
	var before: int = main.run.spores.size()
	main._extract("You got out")
	await frames(2)
	check(main.run.spores.size() == before + 1 and "and 1 Spore" in main.message.text, "and take home (%s)" % main.message.text)


func _test_fights() -> void:
	await go(4, ["caffeinated", "crowded"], FloorPlan.Kind.FIGHT)
	hold_still()
	var info := main.room.info
	check(main.room.enemies.size() >= 4, "Crowded: more of them (%d)" % main.room.enemies.size())
	for enemy in main.room.enemies:
		check(is_equal_approx(enemy.vitals.max_health, roundf(enemy._stats.stats.max_health * 1.35 * (1.0 + 0.2 * info.depth))), "level 4 health")
		check(enemy._damage == roundf(enemy._stats.stats.attack_damage * (1.05 * main.room._damage_factor())) and enemy._quick == 1.25, "level 4 damage, and Caffeinated")
	var tomato := still_enemy(at(0, 0))
	check(is_equal_approx(tomato._speed(), 4.5 * TILE * 1.25), "faster (%s)" % tomato._speed())
	await beat_all()
	main.run.in_dungeon = false


func _test_volatile() -> void:
	var player := main.player
	await go(3, ["volatile"], FloorPlan.Kind.FIGHT)
	player = main.player
	await beat_all()
	main._clear_shots()
	await frames(2)
	main.room.info.cleared = false
	var enemy := still_enemy(at(0, 0))
	var other := still_enemy(at(1.2, 0))
	player.global_position = at(-0.9, 0)
	player._hurt_safe = 0.0
	player.vitals.heal(1000.0)
	enemy.take_hit(Hit.new(100000.0))
	await frames(30)
	await shot("volatile")
	check(player.vitals.health == player.vitals.max_health and lost(other) == 0.0, "shown first")
	await frames(35)
	check(player.vitals.max_health - player.vitals.health == 13.0, "then it hurts you (%s)" % (player.vitals.max_health - player.vitals.health))
	check(lost(other) == 50.0, "and enemies (%s)" % lost(other))
	player._hurt_safe = 0.0
	player.vitals.heal(1000.0)
	player.vitals.end_effect("scorched")  # the blast is fire
	other.take_hit(Hit.new(100000.0))
	player.global_position = at(-4, 0)
	await frames(70)
	check(player.vitals.health == player.vitals.max_health, "unless you step away")


func _test_uncharted() -> void:
	await go(1, ["uncharted"], FloorPlan.Kind.FIGHT, true)
	check(main.plan.rooms.keys().filter(main.minimap.is_seen) == [main.here], "the map only shows this room")
	await beat_all()
	await frames(2)
	check(spores_here().size() == 1, "and elite rooms always have a Spore (bag %s, cleared %s, refilled %s)" % [main.run.spore_bag, main.room.info.cleared, main.room.info.refilled])
	var cell := main.here
	var spot: Vector2 = spores_here()[0].position
	main.room.leave()
	main._start_plan(main.plan, cell)
	await frames(2)
	check(spores_here().size() == 1 and spores_here()[0].position == spot, "it's still there when you come back")


	# Even if the last enemy gets away.
	await go(1, ["uncharted"], FloorPlan.Kind.FIGHT, true)
	while main.room.enemies.size() > 1:
		await beat(main.room.enemies[0])
	main.player.global_position = at(-18, 0)
	main.room.enemies[0].global_position = at(8, 0)
	main.room.enemies[0].left.emit()
	await frames(2)
	check(main.room.info.cleared and spores_here().size() == 1, "also when the last one runs off")


func _test_famine() -> void:
	await go(1, ["famine"], FloorPlan.Kind.SAFE)
	check(not main.room.has_node("Stockpot") and main.room.usable_nearby() == null and not "stockpot" in main.message.text, "no stockpot")
	await shot("famine")
	main.player.position = main.room.position
	await frames(2)
	check("leave" in main.prompt.text, "but the way out is there")


func _test_restless() -> void:
	for mods: Array in [["restless"], ["famine"]]:
		await go(1, mods, FloorPlan.Kind.FIGHT)
		main.room.info.refilled = true
		var kinds := main.room.enemies.size()
		for i in 12:
			still_enemy(at(-6 + i, 3))
		await beat_all()
		var items := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node).size()
		check((items >= kinds + 12) == (mods[0] == "restless"), "%s: refilled rooms drop %d from %d" % [mods[0], items, kinds + 12])


func _test_rewards() -> void:
	# All minibosses in one run always give the next level.
	await go(2, ["famine"], FloorPlan.Kind.MINIBOSS)
	for room: FloorPlan.RoomInfo in main.plan.rooms.values():
		if room != main.room.info:
			room.cleared = true
	await beat_all()
	await frames(2)
	check(spores_here().size() == 1 and spores_here()[0].spore.level == 3, "the third miniboss gives level 3")
	check(spores_here(true).size() == 1 and spores_here(true)[0].spore.level == 2, "and always a boss Spore")
	await go(0, [], FloorPlan.Kind.MINIBOSS)
	await beat_all()
	await frames(2)
	check(spores_here().size() == 1 and spores_here()[0].spore.level == 1, "a regular dungeon gives level 1")


## What each kind of damage does to you, and what evasion and healing do.
func _test_elements() -> void:
	await go(6, ["twin"], FloorPlan.Kind.FIGHT)
	var player := main.player
	var room := main.room
	for enemy in room.enemies.duplicate():
		enemy.queue_free()
	await frames(2)
	room.info.biome = "desert"
	var ready := func() -> void:
		player._hurt_safe = 0.0
		player._safe_left = 0.0
		player.vitals.health = 100.0
		for effect in ["scorched", "frosted", "envenomed"]:
			player.vitals.end_effect(effect)
	check(player._shares(Hit.new(10.0)) == {"blunt": 0.5, "fire": 0.5}, "half of a hit in the desert is fire")
	check(player._shares(Hit.new(10.0).of("poison")) == {"poison": 1.0}, "venom is venom")
	ready.call()
	check(is_equal_approx(player.take_hit(Hit.new(20.0)), 22.0) and "scorched" in player.vitals.active_effects(), "level 6 takes 10% away, and fire burns on")
	ready.call()
	player.take_hit(Hit.new(20.0).of("fire", true))
	check(player.vitals.active_effects().is_empty(), "but not from the floor")
	ready.call()
	player.take_hit(Hit.new(20.0).of("cold"))
	check("frosted" in player.vitals.active_effects(), "cold slows")
	ready.call()
	player.take_hit(Hit.new(20.0).of("lightning"))
	await frames(2)
	var bolts := room.get_children().filter(func(node: Node) -> bool: return node.get_script() == Bolt)
	check(bolts.size() == 1, "lightning comes back")
	await frames(4)
	await shot("bolt")
	var before := player.vitals.health
	player.global_position += Vector2(3 * TILE, 0)
	await frames(60)
	check(player.vitals.health == before, "but only where you were")
	ready.call()
	check(player.take_hit(Hit.new(5000.0)) == 75.0 and not player.vitals.is_dead(), "no hit kills you from full health")
	main.run.dungeon.kinds = {"arcane": 20.0}
	check(is_equal_approx(player._shares(Hit.new(1.0)).arcane, 0.2), "a Spore adds more on top")
	main.run.dungeon.kinds = {}
	main.run.dungeon.heal = 50.0
	player.start_room()
	player.vitals.health = 10.0
	player.vitals.heal(20.0)
	check(player.vitals.health == 20.0, "and can halve healing")
	main.run.dungeon.heal = 0.0
	# Evasion counts up: 25% is every fourth hit.
	var stat: float = Data.balance.player.stats.evasion
	Data.balance.player.stats.evasion = 25.0
	var missed: Array[bool] = []
	for i in 8:
		ready.call()
		missed.append(player.take_hit(Hit.new(10.0)) == 0.0)
	var expected: Array[bool] = [false, false, false, true, false, false, false, true]
	check(missed == expected, "every fourth hit misses (%s)" % [missed])
	for i in 3:
		ready.call()
		player.take_hit(Hit.new(10.0))
	check(player.is_slippery(), "and you see it coming")
	await shot("slippery")
	ready.call()
	check(player.take_hit(Hit.new(10.0).of("fire", true)) > 0.0 and player.is_slippery(), "fire on the floor doesn't miss")
	Data.balance.player.stats.evasion = stat
	ready.call()


func _test_high_levels() -> void:
	await go(9, ["famine", "restless"], FloorPlan.Kind.MINIBOSS)
	var boss := main.room.enemies[0]
	check(boss.angry and absf(boss._damage - boss._stats.stats.attack_damage * 1.18 * main.room._damage_factor()) <= 0.51, "from level 6 minibosses start furious")
	await go(5, ["famine"], FloorPlan.Kind.MINIBOSS)
	check(not main.room.enemies[0].angry, "but not before")
	await go(8, ["famine", "restless"], FloorPlan.Kind.FIGHT, true)
	var mod := main.room.info.mod
	check(mod != "" and mod in main.room.rules.mods and main.room.rules.mods.size() == 3 and main.plan.rules.mods.size() == 2, "elite rooms have a modifier of their own")
	check(Data.spores.mods[mod].name in main.message.text and "Here: " + Data.spores.mods[mod].name in main.pack.text(), "and say which (%s)" % main.message.text)
	await shot("elite_mod")
	# The way past level 5.
	main.run.boss_level = 0
	await go(5, ["famine"], FloorPlan.Kind.MINIBOSS)
	for room: FloorPlan.RoomInfo in main.plan.rooms.values():
		room.cleared = room.cleared or room != main.room.info
	await beat_all()
	await frames(2)
	check(spores_here()[0].spore.level == 5 and spores_here(true)[0].spore.level == 5, "level 6 stays shut")
	main.run.boss_level = 5
	await go(5, ["famine"], FloorPlan.Kind.MINIBOSS)
	for room: FloorPlan.RoomInfo in main.plan.rooms.values():
		room.cleared = room.cleared or room != main.room.info
	await beat_all()
	await frames(2)
	check(spores_here()[0].spore.level == 6, "until the level 5 Critic is beaten")


func _test_death() -> void:
	var before: int = main.run.spores.size()
	main.run.collect_spore({"level": 1, "mods": ["twin"]})
	main.player._hurt_safe = 0.0
	main.player.vitals.health = 1.0
	main.player.take_hit(Hit.new(10000.0))
	await frames(120)
	check(main.run.spores.size() == before + 1 and "1 Spore" in main.message.text, "dying keeps half of them, rounded up (%s)" % main.message.text)
	main.free()
	await start_game(SAVE)
	check(main.run.spores.size() == before + 1, "and it's saved")
