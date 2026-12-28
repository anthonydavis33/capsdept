extends "res://tests/scene_test.gd"
## Plays whole runs from the kitchen, through the dungeon, and back. Must print RUN OK.

const Room := preload("res://scripts/game/room.gd")
const Data := preload("res://scripts/core/data.gd")
var SAVE := "user://test_run_save_%d.json" % OS.get_process_id()
const KEY_FOR := {Vector2i.UP: KEY_W, Vector2i.DOWN: KEY_S, Vector2i.LEFT: KEY_A, Vector2i.RIGHT: KEY_D}


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	_test_layouts()
	await start_game(SAVE)
	await _test_kitchen()
	await _test_whole_floor()
	await _test_walk_home()
	await _test_death()
	await _test_quit_during_run()
	DirAccess.remove_absolute(SAVE)
	finish("RUN")


## Every layout must leave the middle and the doors free, with no floor cut off.
func _test_layouts() -> void:
	for layout: String in Data.balance.floor.layouts + ["kitchen", "practice", "safe", "dining"]:
		var tiles: TileMapLayer = Room.scene_for(layout).instantiate().get_node("Tiles")
		var room: Room = tiles.get_parent()
		room.tiles = tiles
		var open := room.floor_cells()
		check(tiles.get_used_rect() == Rect2i(-19, -10, 39, 21), layout + " is 39 x 21")
		var kept: Array[Vector2i] = [Vector2i.ZERO, Vector2i(18, 0), Vector2i(-18, 0), Vector2i(0, 9), Vector2i(0, -9)]
		if layout == "dining":  # never has doors
			kept = [Vector2i.ZERO]
		for cell in kept:
			check(cell in open, "%s leaves %s free" % [layout, cell])
		var reached: Array[Vector2i] = [Vector2i.ZERO]
		for cell in reached:
			for side in FloorPlan.SIDES:
				if cell + side in open and cell + side not in reached:
					reached.append(cell + side)
		check(reached.size() == open.size(), layout + " has no floor cut off")
		for cell in tiles.get_used_cells():
			if room.is_door(cell):
				check(room.is_solid(cell), "%s has a wall at %s" % [layout, cell])
		room.free()


## Walks out of a door with the keys, and waits for the next room.
func walk(side: Vector2i) -> void:
	var from := main.room
	main.player.position = from.position + Vector2(side * (Room.HALF - Vector2i.ONE)) * TILE
	key(KEY_FOR[side], true)
	for i in 60:
		await frames(1)
		if main.room != from and not main._between_rooms:
			break
	key(KEY_FOR[side], false)
	await frames(2)
	check(main.room != from, "door %s leads on" % side)


func defeat_all() -> void:
	# Popcorn has a fuse, garlic protects others, eggs have a yolk and clams must be open.
	for i in 200:
		main.player._hurt_safe = 1.0
		for enemy in main.room.enemies.duplicate():
			enemy.take_hit(Hit.new(100000.0))
		await frames(2)
		main.player.vitals.health = 50.0 if not main.room.enemies.is_empty() else main.player.vitals.health
		if main.room.enemies.is_empty():
			return
	check(false, "every enemy can be defeated")


func pickups() -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return "item" in node)


func _test_kitchen() -> void:
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and main.room.enemies.is_empty(), "starts in the kitchen")
	await shot("kitchen")
	await _test_chefs()
	await _test_stands()
	check(main.minimap.plan == main.plan and main.plan.dungeon_cells().filter(main.minimap.is_seen).size() == 4, "the map shows the safe rooms and the first door")
	await tap(KEY_TAB)
	check(main.big_map.visible, "Tab opens the big map")
	await shot("map_kitchen")
	check(main.big_map.found_biomes().is_empty(), "biomes are a secret at first")
	await tap(KEY_TAB)
	check(not main.big_map.visible, "and closes it")
	main.player.position = at(0, -7.5)
	await frames(2)
	check("Critic" in main.prompt.text, "the boss door is there")
	await walk(Vector2i.RIGHT)
	check(main.room.info.kind == FloorPlan.Kind.PRACTICE, "practice is on the right")
	await walk(Vector2i.LEFT)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN, "and back")
	var size: int = main.run.cooking.stock.size()
	await tap(KEY_F3)
	check(main.run.cooking.stock.size() == size, "F3 does nothing outside practice")
	await eat({"side/spice/0": "pepper:3", "appetizer/protein/0": "mushroom:2", "drink/liquid/0": "lemon:2"})
	var plan := main.plan
	await walk(Vector2i.LEFT)
	check(main.run.in_dungeon and main.here == FloorPlan.ENTRANCE and main.plan == plan, "the left door starts a run")
	check(main.run.stat("move_speed") == 720.0 and main.run.potions == 1, "with the meal")
	await _test_weapon_drop()
	check(places("cooking_station.gd").is_empty(), "no cooking in the dungeon")


func places(script: String) -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return node.get_script() != null and node.get_script().resource_path.ends_with(script))


func _test_chefs() -> void:
	var seats := places("waiting_chef.gd")
	check(seats.size() == Data.chefs.size() and seats.all(func(seat: Node) -> bool: return seat.sprite.visible == (seat.chef != "button")), "the other chefs are waiting")
	main.player.position = at(0, 0)
	await frames(2)
	check(not main.prompt.visible, "nothing to use in the middle")
	await tap(KEY_E)
	check(main.run.chef == "button", "E does nothing there")
	for seat: Node2D in seats.slice(1) + [seats[0]]:
		# Walk up to them with the keys, from below.
		main.player.position = seat.position + main.room.position + Vector2(0, 64)
		key(KEY_W, true)
		await frames(20)
		key(KEY_W, false)
		await frames(2)
		check(Data.chefs[seat.chef].name in main.prompt.text, "%s offers to play (%s)" % [seat.chef, main.prompt.text])
		await shot("chef_" + seat.chef)
		var before := main.run.chef
		await tap(KEY_E)
		check(main.run.chef == seat.chef and not seat.sprite.visible, "now playing " + seat.chef)
		check(main.player.sprite.texture == Data.chef_art(seat.chef), "and it shows")
		for other: Node in seats:
			if other.chef == before:
				check(other.sprite.visible, before + " went back")


func _test_stands() -> void:
	var stands := places("weapon_stand.gd")
	check(stands.map(func(stand: Node) -> String: return stand.weapon) == Data.weapons.keys().filter(Data.is_secondary), "a stand for every secondary")
	for stand: Node2D in stands:
		main.player.position = main.room.position + stand.position + Vector2(0, 26)
		await frames(3)
		await tap(KEY_E)
		var owned: bool = stand.weapon in main.run.unlocked
		check((main.run.secondary == stand.weapon) == owned, "%s can %sbe taken" % [stand.weapon, "" if owned else "not "])
		if not owned:
			check("???" in main.prompt.text and Data.weapons[stand.weapon].name not in main.prompt.text, "a locked one stays a mystery")
			await shot("stand_locked")
	check(main.run.secondary == "rolling_pin", "took the rolling pin")
	main.run.choose_secondary("big_ladle")


func _test_weapon_drop() -> void:
	await defeat_all()
	for other: Node in places("weapon_drop.gd"):  # an enemy may have dropped one closer by
		other.free()
	main.room.add_weapon("pot_lid", Vector2(96, 0))
	main.player.position = at(3, 0)
	await frames(2)
	await shot("weapon_drop")
	await tap(KEY_E)
	check(main.run.secondary == "pot_lid", "E takes the weapon (%s, %s in %s at %s, %s)" % [main.run.secondary, main.prompt.text, main.room.info.layout, (main.player.position - main.room.position) / TILE, main.message.text])
	var side := main.room.info.doors[1]  # the first one leads home
	await walk(side)
	await defeat_all()
	await walk(-side)
	check(main.room.enemies.is_empty(), "the room you just left stays empty")
	check("big_ladle" in places("weapon_drop.gd").map(func(drop: Node) -> String: return drop.weapon), "the old one is still on the floor later")
	main.player.position = at(3, 0)
	await frames(2)
	await tap(KEY_E)
	check(main.run.secondary == "big_ladle", "and can be taken back")
	await tap(KEY_E)
	check(main.run.secondary == "pot_lid" and "pot_lid" not in main.run.unlocked, "not owned until you get out")
	main.plan.rooms[main.here + side].visited = false  # so the full tour still goes there


## Visits every room, fights, collects, tries a stockpot, and leaves through a safe room.
func _test_whole_floor() -> void:
	var stock_before: Dictionary = main.run.cooking.stock.duplicate()
	var fought := [0]
	await _explore(main.here, fought)
	check(fought[0] == 13, "fought in the other thirteen rooms (%d)" % fought[0])
	check(main.plan.rooms.keys().all(func(cell: Vector2i) -> bool: return main.plan.rooms[cell].visited or cell == FloorPlan.PRACTICE_CELL), "saw everything")
	check(main.big_map.found_biomes().size() == 3 and biomes_told == 3, "found every biome, and was told (%d)" % biomes_told)
	check(refills_met > 0, "and met enemies on the way back (%d times)" % refills_met)
	await tap(KEY_TAB)
	await shot("floor_done")
	await tap(KEY_TAB)
	var safe := main.plan.rooms.keys().filter(func(cell: Vector2i) -> bool: return main.plan.rooms[cell].kind == FloorPlan.Kind.SAFE)
	await _walk_to(safe[0])
	await tap(KEY_E)
	check(main.run.in_dungeon, "E only works on the way out")
	main.player.position = main.room.position
	await frames(2)
	check("leave with" in main.prompt.text, "prompt shows")
	await shot("way_out")
	var bag: Dictionary = main.run.bag.duplicate()
	var size: int = main.run.bag_size()
	check(size >= 9, "found plenty (%d)" % size)
	var plan := main.plan
	await take_way_out()
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and not main.run.in_dungeon and main.plan != plan, "back in the kitchen, with a new dungeon")
	for item: String in bag:
		check(main.run.cooking.count(item) == stock_before.get(item, 0) + bag[item], "kept every " + item)
	check(main.run.cooking.meal.is_empty() and main.run.cooking.extras.is_empty() and main.run.stat("move_speed") == 600.0, "the meal is over")
	check(str(size) in main.message.text, "says how much")
	check("pot_lid" in main.run.unlocked and "Pot Lid" in main.message.text and main.run.secondary == "pot_lid", "the weapon is unlocked")
	await shot("unlocked")


var refills_met := 0
var seen_biomes: Array[String] = []
var tried_pot := false
var biomes_told := 1  # the first one came before the tour


func _explore(cell: Vector2i, fought: Array) -> void:
	var info := main.plan.rooms[cell]
	check(main.here == cell and main.room.info == info, "in the right room")
	if not info.cleared:
		fought[0] += 1
		await _check_fight(info)
	elif info.kind == FloorPlan.Kind.SAFE:
		check(main.room.enemies.is_empty(), "no enemies in a safe room")
		if not tried_pot and main.run.bag_size() >= 3:
			tried_pot = true
			await _test_stockpot()
	for side in info.doors:
		var next := cell + side
		check((side in main.room.elite_doors) == main.plan.rooms[next].is_dangerous(), "dangerous doors are marked")
		if main.plan.rooms[next].elite and not main.plan.rooms[next].visited:
			await shot("elite_door")
		if not main.plan.rooms[next].visited:
			var is_new: bool = not main.plan.biome_cells(main.plan.rooms[next].biome).any(func(other: Vector2i) -> bool: return main.plan.rooms[other].visited)
			await walk(side)
			check(("found the" in main.message.text) == is_new, "says when you find a biome (%s)" % main.message.text)
			biomes_told += int(is_new)
			await _explore(next, fought)
			await _clear_way()
			await walk(-side)
			await _clear_way()


## Beats enemies that came back, if there are any.
func _clear_way() -> void:
	var info := main.room.info
	if info.cleared:
		check(main.room.enemies.is_empty(), "cleared rooms are empty")
		return
	refills_met += 1
	check(info.refilled and not main.room.enemies.is_empty() and main.minimap.has_enemies(main.here), "the map warned about it")
	var before := pickups().size()
	var enemies := main.room.enemies.size()
	var weapons := places("weapon_drop.gd").size()
	await defeat_all()
	check(pickups().size() - before <= enemies and places("weapon_drop.gd").size() == weapons, "they drop less")
	await _collect()


func _test_stockpot() -> void:
	var pot: Node2D = places("stockpot.gd")[0]
	main.player.position = main.room.position + pot.position + Vector2(0, 40)
	await frames(2)
	await shot("safe_room")
	await tap(KEY_E)
	var menu := main.stockpot_menu
	check(menu.visible and paused, "E opens the stockpot")
	var before: int = main.run.bag_size()
	for i in 2:
		await click_on(menu.bag_list.get_child(0))
	check(main.run.bag_size() == before - 2 and menu.stew.parts.size() == 2, "a click puts it in")
	await click_on(menu.pot_list.get_child(0))
	check(main.run.bag_size() == before - 1 and menu.stew.parts.size() == 1, "and takes it out")
	main.player.vitals.health = 20.0
	await click_on(menu.eat_button)
	check(not menu.visible and not paused and main.player.vitals.health >= 32.0 and main.run.cooking.extras.is_empty(), "eating it raw only heals (%s)" % main.player.vitals.health)
	await tap(KEY_E)
	await click_on(menu.bag_list.get_child(0))
	var item: String = menu.stew.parts[0].item
	await tap(KEY_ESCAPE)
	check(not menu.visible and not paused, "Esc leaves it simmering")
	main._on_room_cleared()
	await tap(KEY_E)
	await shot("stockpot")
	await click_on(menu.eat_button)
	check(main.run.cooking.extras.size() == 1 and main.run.cooking.extras[0].get_slice(":", 0) == item.get_slice(":", 0) and "Added to your Main Dish" in main.message.text, "simmered, it joins the meal (%s)" % main.message.text)
	await shot("stew_eaten")
	await tap(KEY_E)
	await click_on(menu.bag_list.get_child(0))  # for the map
	await tap(KEY_ESCAPE)


func click_on(control: Control) -> void:
	await point_at(control.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)


## Out through the kitchen door you came in by.
func _test_walk_home() -> void:
	await eat({"side/spice/0": "pepper:3"})
	await walk(Vector2i.LEFT)
	await defeat_all()
	main.run.collect("salt:3", 2)
	var salt: int = main.run.cooking.count("salt:3")
	await walk(Vector2i.RIGHT)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and not main.run.in_dungeon and main.run.cooking.count("salt:3") == salt + 2, "walking home keeps everything")
	check("made it home" in main.message.text and main.run.cooking.meal.is_empty(), "and ends the run")
	check(main.player.position.x < main.room.position.x - 16 * TILE, "you stand at the door")
	await walk(Vector2i.LEFT)
	check(main.run.in_dungeon and not main.room.enemies.is_empty(), "and can go straight back in")
	main.run.in_dungeon = false
	main.go_to_kitchen("")
	await frames(3)


func _check_miniboss(info: FloorPlan.RoomInfo) -> void:
	var rules: Dictionary = Data.biomes[info.biome]
	var boss := main.room.enemies[0]
	check(main.room.enemies.size() == 1 and boss._stats.name == Data.balance.enemies[rules.miniboss].name, "the miniboss is there, alone")
	check(boss.vitals.max_health == roundf(boss._stats.stats.max_health * (1.0 + 0.1 * info.depth)), "tougher the deeper it is")
	check(main.room.is_solid(info.doors[0] * Room.HALF) and main.boss_bar.visible and boss._stats.name in main.message.text, "doors lock, and it's announced")
	await frames(100)
	await shot("lair_" + info.biome)
	await defeat_all()
	check(info.cleared and pickups().any(func(pickup: Node) -> bool: return pickup.item.begins_with(boss_drop(info))), "it drops its own ingredient")
	await _collect()


func boss_drop(info: FloorPlan.RoomInfo) -> String:
	return Data.balance.enemies[Data.biomes[info.biome].miniboss].ingredient


func _check_fight(info: FloorPlan.RoomInfo) -> void:
	if info.kind == FloorPlan.Kind.MINIBOSS:
		await _check_miniboss(info)
		return
	if info.kind == FloorPlan.Kind.PAGE:
		check(main.room.enemies.size() == 1 and main.room.enemies[0]._stats.has("look") and main.boss_bar.visible, "a guardian, alone")
		await defeat_all()
		check(info.cleared and not pickups().is_empty(), "it drops something")
		await _collect()
		return
	var room := main.room
	check(room.enemies.all(func(enemy: Node) -> bool: return Data.biomes[info.biome].enemies.any(func(kind: String) -> bool: return Data.balance.enemies[kind] == enemy._stats)), "only enemies from the " + info.biome)
	check(room.enemies.size() >= (4 if info.elite else 3) and room.enemies.size() <= (9 if info.elite else 8), "has a group (%d)" % room.enemies.size())
	for enemy in room.enemies:
		var base: float = enemy._stats.stats.max_health
		check(is_equal_approx(enemy.vitals.max_health, roundf(base * (1.0 + 0.2 * info.depth) * (1.5 if info.elite else 1.0))), "health grows with depth")
		check(enemy._damage == roundf(roundf(enemy._stats.stats.attack_damage * (1.4 if info.elite else 1.0)) * (1.25 * (1.0 + 0.1 * mini(info.depth - 1, 5)))), "deeper enemies hit harder, and elites even more")
		check(enemy.position.distance_to(main.player.position - room.position) > 5.0 * TILE, "nobody starts on top of you")
	if info.biome not in seen_biomes:
		seen_biomes.append(info.biome)
		await frames(50)
		await shot("biome_" + info.biome)
	var side: Vector2i = info.doors[0]
	check(room.is_solid(side * Room.HALF), "doors lock")
	if info.elite:
		await frames(60)
		await shot("elite")
	var expected := room.enemies.map(func(enemy: Node) -> String: return enemy.ingredient()).filter(func(id: String) -> bool: return id != "")
	main.player.vitals.health = 50.0
	var bag_before: Dictionary = main.run.bag.duplicate()
	await defeat_all()
	var dropped := pickups().map(func(pickup: Node) -> String: return pickup.item.get_slice(":", 0))
	for item: String in main.run.bag:  # one that fell at the player's feet is in the bag already
		for i in main.run.bag[item] - bag_before.get(item, 0):
			dropped.append(item.get_slice(":", 0))
	for id: String in expected:
		check(dropped.count(id) >= expected.count(id), "every enemy drops its own (%s in %s)" % [id, dropped])
	check(info.cleared and not room.is_solid(side * Room.HALF), "doors open once it's clear")
	check(main.player.vitals.health == 58.0, "mushroom heals after a room")
	check(not pickups().is_empty(), "drops")
	var spots := {}
	for pickup in pickups():
		spots[room.cell_at(pickup.global_position)] = true
	check(spots.size() == pickups().size(), "every drop has its own tile")
	await _collect()


func _collect() -> void:
	var before: int = main.run.bag_size()
	var found := pickups()
	for pickup in found:
		if is_instance_valid(pickup):  # may have been picked up along with the last one
			main.player.position = pickup.global_position
			await frames(3)
	check(main.run.bag_size() == before + found.size(), "everything goes in the bag")


func _walk_to(goal: Vector2i) -> void:
	var from := {main.here: main.here}
	var queue: Array[Vector2i] = [main.here]
	for cell in queue:
		for side in main.plan.rooms[cell].doors:
			if not from.has(cell + side):
				from[cell + side] = cell
				queue.append(cell + side)
	var steps: Array[Vector2i] = []
	var at_cell := goal
	while at_cell != main.here:
		steps.push_front(at_cell - from[at_cell])
		at_cell = from[at_cell]
	for step in steps:
		await walk(step)
		await _clear_way()


func _test_death() -> void:
	await eat({"side/spice/0": "pepper:3"})
	await walk(Vector2i.LEFT)
	var stock: Dictionary = main.run.cooking.stock.duplicate()
	main.run.hold("pepper_bomb")
	main.run.collect("salt:3", 5)
	main.player.vitals.health = 1.0
	main.player.take_hit(Hit.new(1000.0))
	await frames(120)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and main.player.vitals.health == 100.0, "wakes up in the kitchen")
	stock["salt:3"] = stock.get("salt:3", 0) + 3
	check(main.run.cooking.stock == stock, "kept 3 of 5, and all stock")
	check(main.run.cooking.meal.is_empty(), "lost the meal")
	check(main.run.secondary == "pot_lid" and "pepper_bomb" not in main.run.unlocked and "Pepper Bomb" in main.message.text, "lost the weapon that wasn't owned yet")
	main.run.choose_chef("enoki")


## Restarting the game keeps the kitchen, but not the bag or the meal of an unfinished run.
func _test_quit_during_run() -> void:
	await eat({"main_dish/spice/0": "pepper:2"})
	var stock: Dictionary = main.run.cooking.stock.duplicate()
	main.free()
	await start_game(SAVE)
	check(main.run.cooking.stock == stock and not main.run.cooking.meal.is_empty(), "quitting in the kitchen loses nothing")
	check(main.run.chef == "enoki" and main.run.secondary == "pot_lid", "nor the chef and weapon")
	await walk(Vector2i.RIGHT)
	await tap(KEY_F4)
	check(main.run.secondary == "pepper_bomb", "trying one in practice")
	await walk(Vector2i.LEFT)
	check(main.run.secondary == "pot_lid" and main.run.unlocked.size() == 3, "ends in the kitchen")
	check("caramelized" not in main.run.cooking.known_reactions and main.run.cooking.known.has("pepper/main_dish"), "discoveries are kept")
	await walk(Vector2i.LEFT)
	main.run.hold("pepper_bomb")
	main.run.collect("salt:3", 5)
	main.free()
	await start_game(SAVE)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN, "starts in the kitchen again")
	check(main.run.cooking.stock == stock and main.run.cooking.meal.is_empty(), "the bag and the meal are gone")
	check(main.run.secondary == "pot_lid" and "pepper_bomb" not in main.run.unlocked, "and so is the found weapon")
