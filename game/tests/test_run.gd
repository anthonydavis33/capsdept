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
	await _test_death()
	await _test_quit_during_run()
	DirAccess.remove_absolute(SAVE)
	finish("RUN")


## Every layout must leave the middle and the doors free, with no floor cut off.
func _test_layouts() -> void:
	for layout: String in Data.balance.floor.layouts + ["kitchen", "practice"]:
		var tiles: TileMapLayer = Room.scene_for(layout).instantiate().get_node("Tiles")
		var room: Room = tiles.get_parent()
		room.tiles = tiles
		var open := room.floor_cells()
		check(tiles.get_used_rect() == Rect2i(-14, -8, 29, 17), layout + " is 29 x 17")
		for cell: Vector2i in [Vector2i.ZERO, Vector2i(13, 0), Vector2i(-13, 0), Vector2i(0, 7), Vector2i(0, -7)]:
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
	await walk(Vector2i.LEFT)
	check(main.room.info.kind == FloorPlan.Kind.PRACTICE, "practice is on the left")
	await walk(Vector2i.RIGHT)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN, "and back")
	var size: int = main.run.cooking.stock.size()
	await tap(KEY_F3)
	check(main.run.cooking.stock.size() == size, "F3 does nothing outside practice")
	await eat({"side/spice/0": "pepper:3", "appetizer/protein/0": "mushroom:2", "drink/liquid/0": "lemon:2"})
	await walk(Vector2i.UP)
	check(main.run.in_dungeon and main.room.info.kind == FloorPlan.Kind.START, "the top door starts a run")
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
	main.room.add_weapon("pot_lid", Vector2(96, 0))
	main.player.position = at(3, 0)
	await frames(2)
	await shot("weapon_drop")
	await tap(KEY_E)
	check(main.run.secondary == "pot_lid", "E takes the weapon")
	await walk(main.room.info.doors[0])
	await defeat_all()
	main.room.info.visited = false  # so the full tour still goes there
	await walk(-main.here)
	check(places("weapon_drop.gd").map(func(drop: Node) -> String: return drop.weapon) == ["big_ladle"], "the old one is still on the floor later")
	main.player.position = at(3, 0)
	await frames(2)
	await tap(KEY_E)
	check(main.run.secondary == "big_ladle", "and can be taken back")
	await tap(KEY_E)
	check(main.run.secondary == "pot_lid" and "pot_lid" not in main.run.unlocked, "not owned until you get out")


## Visits every room, fights, collects, and leaves by the farthest way out.
func _test_whole_floor() -> void:
	var stock_before: Dictionary = main.run.cooking.stock.duplicate()
	var counts := {}
	var fought := [0]
	var kinds := {}
	await _explore(Vector2i.ZERO, fought, counts, kinds)
	check(fought[0] == 8, "fought in the other eight rooms (%d)" % fought[0])
	check(main.plan.rooms.values().all(func(room: FloorPlan.RoomInfo) -> bool: return room.visited and room.cleared), "whole floor cleared")
	await shot("floor_done")
	var way := main.plan.rooms.keys().filter(func(cell: Vector2i) -> bool: return main.plan.rooms[cell].kind == FloorPlan.Kind.EXIT)
	await _walk_to(way[0])
	await tap(KEY_E)
	check(main.run.in_dungeon, "E only works on the way out")
	main.player.position = main.room.position
	await frames(2)
	check(main.prompt.visible, "prompt shows")
	await shot("way_out")
	var bag: Dictionary = main.run.bag.duplicate()
	var size: int = main.run.bag_size()
	check(size >= 9, "found plenty (%d)" % size)
	await tap(KEY_E)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and not main.run.in_dungeon, "back in the kitchen")
	for item: String in bag:
		check(main.run.cooking.count(item) == stock_before.get(item, 0) + bag[item], "kept every " + item)
	check(main.run.cooking.meal.is_empty() and main.run.stat("move_speed") == 600.0, "the meal is over")
	check(str(size) in main.message.text, "says how much")
	check("pot_lid" in main.run.unlocked and "Pot Lid" in main.message.text and main.run.secondary == "pot_lid", "the weapon is unlocked")
	await shot("unlocked")


func _explore(cell: Vector2i, fought: Array, counts: Dictionary, kinds: Dictionary) -> void:
	var info := main.plan.rooms[cell]
	check(main.here == cell and main.room.info == info, "in the right room")
	if not info.cleared:
		fought[0] += 1
		await _check_fight(info)
	for side in info.doors:
		check((side in main.room.elite_doors) == main.plan.rooms[cell + side].elite, "elite doors are marked")
		if main.plan.rooms[cell + side].elite and not main.plan.rooms[cell + side].visited:
			await shot("elite_door")
		if not main.plan.rooms[cell + side].visited:
			await walk(side)
			await _explore(cell + side, fought, counts, kinds)
			await walk(-side)
			check(main.room.enemies.is_empty(), "cleared rooms stay empty")


func _check_fight(info: FloorPlan.RoomInfo) -> void:
	var room := main.room
	check(room.enemies.size() >= (3 if info.elite else 2) and room.enemies.size() <= (6 if info.elite else 5), "has a group (%d)" % room.enemies.size())
	for enemy in room.enemies:
		var base: float = enemy._stats.stats.max_health
		check(is_equal_approx(enemy.vitals.max_health, roundf(base * (1.0 + 0.2 * info.depth) * (1.5 if info.elite else 1.0))), "health grows with depth")
		check(enemy._damage == roundf(enemy._stats.stats.attack_damage * (1.4 if info.elite else 1.0)), "elites hit harder")
		check(enemy.position.distance_to(main.player.position - room.position) > 5.0 * TILE, "nobody starts on top of you")
	var side: Vector2i = info.doors[0]
	check(room.is_solid(side * Room.HALF), "doors lock")
	if info.elite:
		await frames(60)
		await shot("elite")
	var expected := room.enemies.map(func(enemy: Node) -> String: return enemy.ingredient()).filter(func(id: String) -> bool: return id != "")
	main.player.vitals.health = 50.0
	await defeat_all()
	var dropped := pickups().map(func(pickup: Node) -> String: return pickup.item.get_slice(":", 0))
	for id: String in expected:
		check(dropped.count(id) >= expected.count(id), "every enemy drops its own (%s in %s)" % [id, dropped])
	check(info.cleared and not room.is_solid(side * Room.HALF), "doors open once it's clear")
	check(main.player.vitals.health == 58.0, "mushroom heals after a room")
	check(not pickups().is_empty(), "drops")
	var spots := {}
	for pickup in pickups():
		spots[room.cell_at(pickup.global_position)] = true
	check(spots.size() == pickups().size(), "every drop has its own tile")
	if info.depth == 1:
		return  # Left on the floor, to see that they're still there later.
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
		if main.plan.rooms[main.here].depth == 1 and not pickups().is_empty():
			await _collect()


func _test_death() -> void:
	await eat({"side/spice/0": "pepper:3"})
	await walk(Vector2i.UP)
	var stock: Dictionary = main.run.cooking.stock.duplicate()
	main.run.hold("pepper_bomb")
	main.run.collect("salt:3", 5)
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
	await walk(Vector2i.LEFT)
	await tap(KEY_F4)
	check(main.run.secondary == "pepper_bomb", "trying one in practice")
	await walk(Vector2i.RIGHT)
	check(main.run.secondary == "pot_lid" and main.run.unlocked.size() == 3, "ends in the kitchen")
	check("caramelized" not in main.run.cooking.known_reactions and main.run.cooking.known.has("pepper/main_dish"), "discoveries are kept")
	await walk(Vector2i.UP)
	main.run.hold("pepper_bomb")
	main.run.collect("salt:3", 5)
	main.free()
	await start_game(SAVE)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN, "starts in the kitchen again")
	check(main.run.cooking.stock == stock and main.run.cooking.meal.is_empty(), "the bag and the meal are gone")
	check(main.run.secondary == "pot_lid" and "pepper_bomb" not in main.run.unlocked, "and so is the found weapon")
