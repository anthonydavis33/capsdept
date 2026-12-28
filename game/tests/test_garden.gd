extends "res://tests/scene_test.gd"
## Rooms that are grown from their walls: maps with high ground, the way out, and the chefs' animations.
## Must print GARDEN OK.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const SAVE := "user://test_garden.json"
const SHOW := ["crab", "clam", "popcorn", "lemon", "pufferfish", "calamari",
	"onion", "garlic", "rat", "kettle", "egg", "dough", "baron",
	"cactus", "cactling", "scarab", "scorpion", "vulture", "twister", "cobra",
	"gingerbread", "donut", "cupcake", "croissant", "macaron", "cake_queen"]


func _run() -> void:
	await start_game(SAVE)
	if shots != "":
		await _test_way_home()
		await _take_pictures()
		finish("GARDEN")
		return
	for map: String in Data.grown:
		for mirrored: bool in [false, true]:
			await enter_map(map, mirrored)
			_check_map(map)
	await _test_ledge()
	await _test_enemies()
	await _test_animations()
	await _test_way_home()
	DirAccess.remove_absolute(SAVE)
	finish("GARDEN")


## A dungeon of one room with every door, or only some.
func enter_map(map: String, mirrored: bool = false, layout: String = "open", kind: FloorPlan.Kind = FloorPlan.Kind.FIGHT, cleared: bool = true) -> void:
	var plan: FloorPlan = FloorPlan.with_dungeon(RandomNumberGenerator.new())
	var info: FloorPlan.RoomInfo = plan.rooms[FloorPlan.ENTRANCE]
	info.kind = kind
	info.biome = "garden"
	info.layout = "safe" if kind == FloorPlan.Kind.SAFE else layout
	info.map = map
	info.mirrored = mirrored
	info.cleared = cleared
	info.elite = false
	if map != "" or kind == FloorPlan.Kind.SAFE:
		info.doors.assign(FloorPlan.SIDES)
		for side in FloorPlan.SIDES:
			if not plan.rooms.has(FloorPlan.ENTRANCE + side):
				plan.rooms[FloorPlan.ENTRANCE + side] = FloorPlan.RoomInfo.new(FloorPlan.Kind.FIGHT, "open")
				plan.rooms[FloorPlan.ENTRANCE + side].biome = "garden"
	if kind == FloorPlan.Kind.SAFE:
		info.stew = preload("res://scripts/core/stew.gd").new()
	main.run.in_dungeon = true
	main._start_plan(plan, FloorPlan.ENTRANCE)
	await frames(2)


## Everywhere can be reached from the middle, and high ground only by its stairs.
func _check_map(map: String) -> void:
	var room := main.room
	var open := room.floor_cells()
	var reached: Array[Vector2i] = [Vector2i.ZERO]
	check(Vector2i.ZERO in open, map + " leaves the middle free")
	for cell in reached:
		for side in FloorPlan.SIDES:
			if cell + side in open and cell + side not in reached:
				reached.append(cell + side)
				var climbs: bool = room.high.has(cell) != room.high.has(cell + side)
				check(not climbs or room.stairs.has(cell) or room.stairs.has(cell + side), "%s has an edge or stairs at %s" % [map, cell])
	check(reached.size() == open.size(), "%s has no floor cut off (%d of %d)" % [map, reached.size(), open.size()])
	for side in FloorPlan.SIDES:
		check(side * (Data.ROOM_HALF - Vector2i.ONE) in reached, "%s has a way to the door at %s" % [map, side])


func spot(x: float, y: float) -> Vector2:
	return main.room.position + Vector2(x, y) * TILE


func where() -> Vector2:
	return (main.player.global_position - main.room.position) / TILE


func hold(code: Key, count: int) -> void:
	key(code, true)
	await frames(count)
	key(code, false)


func _test_ledge() -> void:
	await enter_map("hollow")
	var player := main.player
	player.position = spot(-12, 1)
	await hold(KEY_W, 40)
	check(where().y > -0.7, "can't walk up the ledge (%s)" % where())
	key(KEY_W, true)
	await tap(KEY_SPACE)
	await frames(30)
	key(KEY_W, false)
	check(where().y > -0.7, "can't dash up it (%s)" % where())
	player.position = spot(-6, 1)
	await hold(KEY_W, 40)
	check(where().y < -2.6, "the stairs go up (%s)" % where())
	player.position = spot(-12, -4)
	await hold(KEY_S, 40)
	check(where().y < -2.4, "can't walk off (%s)" % where())
	await frames(60)
	key(KEY_S, true)
	await tap(KEY_SPACE)
	await frames(25)
	key(KEY_S, false)
	check(where().y > -0.6, "dashing gets you down (%s)" % where())
	# From every tile of high ground, in every direction, a dash ends where you can stand.
	for map: String in Data.grown.keys().filter(func(id: String) -> bool: return id != "hollow"):
		await enter_map(map)
		player = main.player
		player.run.cooking.meal.clear()
		var starts: Array = main.room.high.keys().filter(func(cell: Vector2i) -> bool: return not main.room.is_solid(cell) and FloorPlan.SIDES.any(func(side: Vector2i) -> bool: return main.room.rims.has(cell + side)))
		for i in range(0, starts.size(), 3):
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1).normalized(), Vector2(-1, -1).normalized()]:
				player.global_position = main.room.centre_of(starts[i])
				player.dodge_wait = 0.0
				await frames(1)
				player._dodge(way)
				await frames(24)
				check(player._dash_left == 0.0 and not main.room.is_solid(main.room.cell_at(player.global_position)), "%s: a dash from %s to %s ends well (%s)" % [map, starts[i], way, where()])
	await enter_map("hollow")
	player = main.player
	player.position = spot(-10, -4)
	await frames(2)
	await point_at(screen(spot(-10, 4)))
	await button(true)
	var over := false
	for i in 60:
		await frames(1)
		over = over or get_nodes_in_group("shots").any(func(one: Node2D) -> bool: return one.global_position.y > main.room.position.y + 8.0)
	await button(false)
	check(over, "shots fly over the edge")


## Everything that lives here finds you on another level, or hits you from where it is.
func _test_enemies() -> void:
	for kind: String in Data.biomes.garden.enemies + ["dough"]:
		for up: bool in [false, true]:
			await enter_map("bank")
			var player := main.player
			player.position = spot(10, -7) if up else spot(-14, 0)
			player.run.cooking.meal.clear()
			await frames(2)
			var enemy := main.room.spawn_enemy(kind, (Vector2(-12, 6) if up else Vector2(15, -7)) * TILE, 1.0)
			var health: float = player.vitals.health
			var met := false
			for i in 1100:
				await frames(1)
				if not is_instance_valid(enemy) or main.room.enemies.is_empty():
					break
				check(not main.room.rims.has(main.room.cell_at(enemy.global_position)) or kind == "honey", "%s never stands on an edge" % kind)
				met = met or player.vitals.health < health or enemy.global_position.distance_to(player.global_position) < (5.0 if kind == "chili" else 2.5) * TILE  # it stays on its circle
				if met:
					break
			check(met, "%s gets to you %s (%s)" % [kind, "up there" if up else "from high ground", (enemy.global_position - main.room.position) / TILE if is_instance_valid(enemy) else "gone"])


func _test_animations() -> void:
	await enter_map("", false, "open")
	for chef: String in Data.chefs:
		main.run.choose_chef(chef)
		await _test_moves(chef)
	await _test_enemy_moves()
	main.run.choose_chef("button")


func _test_moves(chef: String) -> void:
	var player := main.player
	var moves: Dictionary = Data.moves[chef]
	var is_in := func(move: String) -> bool:
		var row := player.sprite.frame / Fighter.DIRECTIONS
		return row >= moves[move].row and row < moves[move].row + moves[move].frames
	player.position = spot(0, 3)
	await frames(20)
	check(player.sprite.texture == Data.chef_art(chef) and is_in.call("idle"), chef + " breathes")
	await point_at(screen(spot(12, 3)))
	key(KEY_D, true)
	var seen := {}
	for i in 40:
		await frames(1)
		seen[player.sprite.frame] = true
	check(is_in.call("run") and seen.size() >= 8, "%s runs (%d pictures)" % [chef, seen.size()])
	await tap(KEY_SPACE)
	await frames(2)
	check(is_in.call("dash"), chef + " dashes")
	key(KEY_D, false)
	await frames(40)
	player._hurt_safe = 0.0
	player._safe_left = 0.0
	player.take_hit(Hit.new(5.0))
	await frames(3)
	check(is_in.call("hurt"), chef + " flinches")
	await frames(40)
	check(is_in.call("idle"), chef + " calms down")


func _test_way_home() -> void:
	await enter_map("hollow", false, "safe", FloorPlan.Kind.SAFE)
	await shot("g_hollow")
	main.player.position = spot(0, 0)
	await frames(4)
	await tap(KEY_E)
	await frames(14)
	await shot("g_wrapped")
	for i in 200:
		await frames(1)
		if not main._between_rooms:
			break
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN, "home")
	var home: Vector2 = main.room.get_node("Mycelium").global_position
	check(main.player.global_position.distance_to(home) < 80.0 and main.player.sprite.material == null and main.player.visible, "next to the Mycelium")
	await hold(KEY_D, 20)
	check(main.player.global_position.x > home.x + 20.0, "and free to walk")
	await shot("g_kitchen")


func _take_pictures() -> void:
	for map: String in Data.biomes.garden.maps:
		await enter_map(map, false, "open", FloorPlan.Kind.FIGHT, false)
		await frames(30)
		await shot("g_" + map)
	for layout: String in ["open", "lanes", "winding", "islands", "scatter", "chambers"]:
		await enter_map("", false, layout, FloorPlan.Kind.FIGHT, layout in ["open", "winding"])
		await frames(30)
		await shot("g_l_" + layout)
	await enter_map("", false, "open")
	for step: Array in [[KEY_D, Vector2(14, 0), "east"], [KEY_A, Vector2(-14, 0), "west"], [KEY_W, Vector2(0, -9), "north"], [KEY_S, Vector2(0, 9), "south"], [KEY_A, Vector2(14, -3), "back"]]:
		main.player.position = spot(0, 1)
		await point_at(screen(spot(step[1].x, step[1].y)))
		key(step[0], true)
		await frames(9)
		await shot("p_" + step[2])
		if step[2] == "east":
			await tap(KEY_SPACE)
			await frames(3)
			await shot("p_dash")
		key(step[0], false)
		await frames(20)
	main.player.position = spot(0, 1)
	main.player.aim_direction = Vector2.DOWN
	await enter_map("", false, "safe", FloorPlan.Kind.SAFE)
	main.plan.rooms[main.here].biome = "shore"
	var plan := main.plan
	main._start_plan(plan, FloorPlan.ENTRANCE)
	await frames(10)
	await shot("g_safe_home")


## Every animation is on its sheet, and an enemy shows the one for what it does.
func _test_enemy_moves() -> void:
	for kind: String in Data.moves:
		if kind not in Data.balance.enemies:
			continue
		var enemy := await new_enemy(spot(8, 0), kind)
		var rows := 1
		for move: String in Data.moves[kind]:
			check(int(Data.moves[kind][move].row) == rows, "%s: %s comes next" % [kind, move])
			rows += int(Data.moves[kind][move].frames)
		check(enemy.sprite.vframes == rows and enemy.sprite.texture.get_height() * Fighter.DIRECTIONS == enemy.sprite.texture.get_width() * rows, kind + " has square frames, all in use")
	for id: String in Data.effects:
		var picture: Texture2D = load("res://art/effects/%s.png" % id)
		check(picture != null and picture.get_width() % int(Data.effects[id].frames) == 0, id + " has all its frames")
	main.player.global_position = spot(-8, 0)
	var tomato := await new_enemy(spot(-3, 0))
	tomato._cooldown = 0.0
	var seen := {}
	for i in 400:
		var row: int = tomato.sprite.frame / Fighter.DIRECTIONS
		for move: String in Data.moves.tomato:
			if row >= Data.moves.tomato[move].row and row < Data.moves.tomato[move].row + Data.moves.tomato[move].frames:
				seen[move] = true
		if tomato.state == Enemy.State.ROLL:
			main.player.global_position = spot(-8, 4)  # out of its way, so it crashes
		if seen.has("dizzy"):
			break
		await frames(1)
	check(seen.has("tuck") and seen.has("ball") and seen.has("dizzy"), "a tomato curls up, rolls and gets dizzy (%s)" % [seen.keys()])
	await clear_enemy()
	main.room._set_doors(false)  # as in a fight, or whatever rolls could leave
	for kind: String in SHOW:
		await _test_shows_all(kind)


## In a fight, an enemy shows each of its movements.
func _test_shows_all(kind: String) -> void:
	main.player.global_position = spot(-8, 0)
	var enemy := await new_enemy(spot(-4, 0), kind)
	enemy._cooldown = 0.0
	var seen := {}
	for i in 1200:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or seen.size() == Data.moves[kind].size():
			break
		var row: int = enemy.sprite.frame / Fighter.DIRECTIONS
		for move: String in Data.moves[kind]:
			if row >= Data.moves[kind][move].row and row < Data.moves[kind][move].row + Data.moves[kind][move].frames:
				seen[move] = true
		main.player.vitals.heal(1000.0)
		if kind == "lemon" and seen.has("throw"):
			main.player.global_position = enemy.global_position + Vector2(-60, 0)  # it backs away
		if kind == "garlic":
			main.player.global_position = enemy.global_position + Vector2(-60, 0)  # it shies away
		elif i == 400 and Data.moves[kind].has("walk") and not seen.has("walk"):
			main.player.global_position = spot(16, 0)  # out of its reach, so it has to come
		if kind == "scarab" and seen.has("walk") and enemy.state != Enemy.State.DIZZY:
			enemy.get_dizzy()
		if kind == "donut" and seen.has("roll"):
			enemy.bounced = maxi(enemy.bounced, int(enemy._stats.bounces) - 1)  # dizzy at the next wall
		if kind == "vulture" and seen.has("dive") and main.room._food().is_empty():
			main.room._add_pickup("egg:1", Vector2.ZERO)
		if kind == "cobra" and enemy.state == Enemy.State.OPEN:
			main.player.global_position = spot(12, 0)  # so its tail closes around nothing
		if kind == "egg" and seen.has("lunge") and not enemy.is_yolk:
			enemy.take_hit(Hit.new(1000.0))
		if kind == "pufferfish" and i % 10 == 9 and seen.has("walk"):
			enemy.take_hit(Hit.new(5.0))
		await frames(1)
	check(seen.size() == Data.moves[kind].size(), "%s shows all its movements (%s)" % [kind, seen.keys()])
	await clear_enemy()
