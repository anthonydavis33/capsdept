extends "res://tests/scene_test.gd"
## The guardians of torn pages, and the rooms they are in. Must print GUARDIANS OK.
## "-- --part=fights", "tricks" or "pages" does only that.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Guardian := preload("res://scripts/game/guardian.gd")
const TornPage := preload("res://scripts/game/torn_page.gd")
const Scraps := preload("res://scripts/game/scraps.gd")
const HotPan := preload("res://scripts/game/hot_pan.gd")
const Imp := preload("res://scripts/game/imp.gd")
const Leftover := preload("res://scripts/game/leftover.gd")
const Wave := preload("res://scripts/game/wave.gd")
const Omen := preload("res://scripts/game/omen.gd")
const Slick := preload("res://scripts/game/slick.gd")
const CakeDoll := preload("res://scripts/game/cake_doll.gd")
const DateBomb := preload("res://scripts/game/date_bomb.gd")
const Spikes := preload("res://scripts/game/spikes.gd")
const Heap := preload("res://scripts/game/heap.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Loot := preload("res://scripts/core/loot.gd")

var save := "user://test_guardians.json"
var hurts := 0.0


func _run() -> void:
	var part := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	save = "user://test_guardians%s.json" % part
	DirAccess.remove_absolute(save)
	await start_game(save)
	Feel.on = shots != ""
	if part != "pages":
		main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
		await frames(3)
	if not part in ["pages", "tricks"]:
		for recipe: String in Data.guardians:
			await _test_fight(recipe)
		await _test_tricks()
	if not part in ["fights", "pages"]:
		await _test_new_tricks()
	if not part in ["fights", "tricks"]:
		await _test_page_room()
		await _test_rumor()
		await _test_kitchen()
	DirAccess.remove_absolute(save)
	finish("GUARDIANS")


func guardian(recipe: String, spot: Vector2, you: Vector2) -> Guardian:
	await clear_enemy()
	main._clear_shots()
	await frames(2)
	main.player.global_position = you
	main.player._hurt_safe = 0.0
	main.player.vitals.heal(1000.0)
	return add_enemy("guardian:" + recipe, spot) as Guardian


## It shows what it does, hits who just stands there, and gets tired.
func _test_fight(recipe: String) -> void:
	var foe := await guardian(recipe, at(0, 0), at(-6, 0))
	foe._cooldown = 0.2
	var warned := -1
	var hit := -1
	var tired := -1
	var pictured := false
	var health := main.player.vitals.max_health
	for i in 1100:
		await frames(1)
		if warned < 0 and foe.state == Enemy.State.WINDUP:
			warned = i
		if main.player.vitals.health < health:
			if hit < 0:
				hit = i
			main.player.vitals.heal(1000.0)
		if tired < 0 and foe.is_weak():
			tired = i
		if not pictured and warned >= 0 and i == warned + 62:
			pictured = true
			await shot("guardian_" + recipe)
		main.player._held_left = 0.0
		if i % 200 == 199:
			main.player.global_position = at(-6, 0)
		if hit >= 0 and tired >= 0 and i > warned + 70:
			break
	check(warned >= 0 and hit > warned + 24, "%s warns you first (%d, %d)" % [recipe, warned, hit])
	check(tired > 0, "%s gets tired" % recipe)
	check(foe.ingredient() in Data.mix_ingredients(recipe) and foe.ingredient() != Data.twists.recipes[recipe].riddle_for, "%s drops something for its dish, and not the answer" % recipe)
	check(foe.title().begins_with("A torn page"), "keeps its secret")
	# Whatever it started is over when it dies.
	foe.vitals.kill()
	await frames(4)
	check(get_nodes_in_group("shots").is_empty(), "%s takes everything along (%s)" % [recipe, get_nodes_in_group("shots")])


func _test_tricks() -> void:
	# The sugar takes one hit, and its splinters come a moment later.
	var foe := await guardian("creme_brulee", at(0, 0), at(-1.2, 0))
	foe.asleep = 1000.0
	foe.shell_left = 3.0
	foe.take_hit(Hit.new(50.0))
	check(lost(foe) == 0.0 and foe.shell_left == 0.0, "the sugar blocks one hit")
	await frames(10)
	check(main.player.vitals.health == main.player.vitals.max_health, "you have time to get away")
	await frames(30)
	check(main.player.vitals.health < main.player.vitals.max_health, "or not")
	foe.take_hit(Hit.new(50.0))
	check(lost(foe) == 50.0, "only one hit")
	# Its pans work for both.
	foe = await guardian("shakshuka", at(0, 0), at(-6, 0))
	foe.asleep = 1000.0
	foe.facing = Vector2.UP
	foe.marker.spokes = 3
	foe._do_shakshuka()
	await frames(2)
	check(foe._in_pan() and not main.player.is_hurried(), "a hot pan at its feet")
	main.player.global_position = foe.global_position + Vector2(26, 0)
	await frames(3)
	check(main.player.is_hurried(), "which works for you too")
	foe.global_position = at(5, 0)
	check(not foe._in_pan(), "lead it away from there")
	# A wave takes you along.
	foe = await guardian("bouillabaisse", at(-10, 5), at(-7, 5))
	foe.asleep = 1000.0
	foe._send_wave(at(-9, 5), Vector2.RIGHT)
	await frames(80)
	check(main.player.global_position.x > at(-3, 0).x and main.player.vitals.health < main.player.vitals.max_health, "a wave carries you off (%.1f)" % ((main.player.global_position.x - main.room.position.x) / TILE))
	# Imps go for you, and you can outrun them.
	foe = await guardian("deviled_egg", at(8, -5), at(-6, 0))
	foe.asleep = 1000.0
	foe._hatch(at(-2, 0))
	await frames(100)
	check(main.player.vitals.health < main.player.vitals.max_health, "an imp comes for you")
	await frames(220)
	check(get_nodes_in_group(Imp.IMPS).is_empty(), "and burns out")
	# A puffball only minds you.
	foe = await guardian("stink_garden", at(8, -5), at(-6, 0))
	foe.asleep = 1000.0
	foe._plant(at(0, 0))
	var other := still_enemy(at(0, 0))
	await frames(40)
	check(lost(other) == 0.0 and get_nodes_in_group("shots").size() == 1, "enemies walk over its puffballs")
	main.player.global_position = at(0.6, 0)
	await frames(12)
	check(main.player.global_position.x > at(1.5, 0).x and main.player.vitals.health < main.player.vitals.max_health, "you don't (%.1f)" % ((main.player.global_position.x - main.room.position.x) / TILE))


func full() -> bool:
	return main.player.vitals.health == main.player.vitals.max_health


func things(script: GDScript) -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return node.get_script() == script and not node.is_queued_for_deletion())


## One that does nothing by itself.
func calm(recipe: String, spot: Vector2, you: Vector2) -> Guardian:
	var foe := await guardian(recipe, spot, you)
	foe.asleep = 1000.0
	foe.facing = foe.global_position.direction_to(you)
	return foe


func _test_new_tricks() -> void:
	# You slide on glaze, and a shove on it sends you further.
	var foe := await calm("roast_carrots", at(-9, 0), at(-6, 0))
	var went: Array[float] = []
	for on_slick: bool in [false, true]:
		main.player.global_position = at(-6, 0)
		main.player.vitals.heal(1000.0)
		main.player._hurt_safe = 0.0
		main.player._safe_left = 0.0
		if on_slick:
			var slick := Slick.new()
			slick.setup(at(-6, 0), main.player, Data.pixels(150), 8.0)
			foe._put(slick)
		await frames(2)
		foe.marker.lane = 1000.0
		foe.marker.radius = 60.0
		foe._do_roast_carrots()
		await frames(60)
		went.append(main.player.global_position.x - at(-6, 0).x)
	check(went[0] > 40.0 and went[1] > went[0] * 1.8, "a shove goes further on glaze (%s)" % [went])
	# It can't be seen in its fog, until it's tired.
	foe = await guardian("pea_soup", at(0, 0), at(-6, 0))
	await frames(5)
	check(foe.sprite.modulate.a == 0.0, "hidden in the fog")
	foe.state = Guardian.State.DIZZY
	foe._state_left = 1.0
	await frames(3)
	check(foe.sprite.modulate.a == 1.0, "but not when it's tired")
	# What hits the cake hits you, unless the honey snaps.
	for far: bool in [false, true]:
		foe = await calm("honey_cake", at(4, -4), at(-3, 0))
		var doll := CakeDoll.new()
		doll.setup(at(-6, 0), main.player, Data.pixels(360))
		foe._put(doll)
		foe._slam_doll(doll, 1)
		if far:
			main.player.global_position = at(3, 0)
		await frames(5)
		await shot("trick_honey_cake")
		await frames(70)
		check(full() == far, "the cake hurts you%s" % (" no more" if far else ""))
	# Its rows leave the ones in between free.
	foe = await calm("tomato_salad", at(0, -5), at(-6, 0))
	foe._warn_rows(0)
	await frames(2)
	await shot("trick_tomato_salad")
	main.player.global_position = at(-6, 0) + Vector2(0, Data.pixels(140))
	await frames(70)
	check(full(), "the next row is free")
	foe._warn_rows(1)
	await frames(70)
	check(not full(), "until it's their turn")
	# Its plants heal it, and wither with it.
	foe = await calm("garden_tonic", at(0, 0), at(-6, 0))
	foe.vitals.health = foe.vitals.max_health * 0.5
	var health := foe.vitals.health
	foe._attacks = 1
	foe._do_garden_tonic()
	await frames(240)
	check(foe.vitals.health > health, "plants heal it")
	foe.vitals.kill()
	await frames(50)
	check(main.room.enemies.is_empty(), "and wither when it dies (%d)" % main.room.enemies.size())
	# Between the hot spots, nothing happens.
	foe = await calm("curry", at(4, -4), at(-3, 0))
	foe._do_curry()
	main.player.global_position += Vector2(Data.pixels(170), 0)
	await frames(75)
	check(full(), "there's a way between the heat")
	# Give the bomb back.
	foe = await calm("stuffed_dates", at(0, 0), at(-6, 0))
	foe._hand_over()
	await frames(40)
	var bomb: DateBomb = things(DateBomb)[0]
	check(bomb.carrier == main.player, "you have the bomb")
	main.player.global_position = at(-1, 0)
	await frames(3)
	check(bomb.carrier == foe, "now it has it")
	main.player.global_position = at(-8, 0)
	health = foe.vitals.health
	await frames(140)
	check(full() and foe.vitals.health < health and foe.is_weak(), "it goes off in its own hands")
	# Its spikes hurt, but don't stop you.
	foe = await calm("prickly_pear_sorbet", at(4, -4), at(-6, 0))
	foe._from = at(-3, 5)
	foe.global_position = at(-3, -5)
	foe._leave_spikes()
	key(KEY_D, true)
	await frames(50)
	key(KEY_D, false)
	check(not full() and main.player.global_position.x > at(-2.5, 0).x, "walking through spikes hurts")
	# It runs into walls.
	foe = await calm("spiced_nuts", at(0, 5), at(-6, -5))
	foe.asleep = 0.0
	foe.facing = Vector2.RIGHT
	foe._stats = foe._stats.duplicate()
	foe._stats.turn = 0.0
	foe._do_spiced_nuts()
	await frames(150)
	check(foe.is_weak(), "a wall stops it for a while")
	# Mole lands late, where you were.
	foe = await calm("mole", at(4, -4), at(-6, 0))
	foe._do_mole()
	await frames(100)
	check(full() and things(Omen).size() == 5, "five marks, and nothing yet")
	await frames(25)
	check(not full(), "after two seconds they land")
	# Cold tea makes you slow.
	foe = await calm("mint_tea", at(4, -4), at(-6, 0))
	foe._do_mint_tea()
	await frames(50)
	check(main.player._tired_left > 0.0, "tea slows you down")
	# Out at the open ends.
	for out: bool in [true, false]:
		foe = await calm("croque_madame", at(4, -4), at(-6, 0))
		foe._close(0.0)
		await frames(20)
		await shot("trick_croque_madame")
		if out:
			main.player.global_position += Vector2(0, 260)
		await frames(50)
		check(full() == out, "the sandwich closes%s" % (" without you" if out else ""))
	# A dash shakes the slices off.
	for dashes: bool in [true, false]:
		foe = await calm("strawberry_tart", at(4, -4), at(-6, 0))
		main.player.slices = 5
		foe._serve()
		await frames(20)
		await shot("trick_strawberry_tart")
		if dashes:
			main.player.dodge_wait = 0.0
			key(KEY_D, true)
			await tap(KEY_SPACE)
			key(KEY_D, false)
			check(main.player.slices == 0, "a dash drops them all")
		await frames(50)
		check(full() == dashes, "you're served%s" % (" nothing" if dashes else ""))
	# Nothing hits it up there.
	foe = await guardian("meringue", at(0, 0), at(-6, 0))
	foe._leaps = 1
	foe._jump_up()
	await frames(25)
	await shot("trick_meringue")
	check(foe.collision_layer == 0 and foe._height > 300.0, "it's out of reach")
	await frames(80)
	check(foe.collision_layer != 0 and foe._height == 0.0, "and it comes down again")
	# Only the real one hurts, and it's the one with a shadow.
	foe = await guardian("gingerbread", at(0, 0), at(-3, 0))
	foe._cooldown = 0.0
	for i in 60:
		await frames(1)
		if foe.state == Enemy.State.WINDUP:
			break
	await frames(20)
	await shot("trick_gingerbread")
	check(get_nodes_in_group("shots").size() == 2, "two doubles")
	# Hitting it while it glows makes it worse.
	var bread: Array[int] = []
	for hit: bool in [false, true]:
		foe = await calm("bread_pudding", at(0, 0), at(-8, 0))
		foe._soaked = 0.0
		foe.state = Enemy.State.WINDUP
		if hit:
			health = foe.vitals.health
			foe.take_hit(Hit.new(200.0))
			check(is_equal_approx(health - foe.vitals.health, 70.0), "it takes less (%s)" % (health - foe.vitals.health))
		foe._do_bread_pudding()
		bread.append(get_nodes_in_group("shots").size())
	check(bread[1] == bread[0] + 8, "and gives it back (%s)" % [bread])
	# Any marshmallow left brings it back, once.
	for step: bool in [true, false]:
		foe = await calm("hot_chocolate", at(4, -4), at(-6, 0))
		foe._do_hot_chocolate()
		await frames(75)
		main.player.global_position = at(-8, 5)
		await frames(5)
		check(foe._marshmallows().size() >= 2, "marshmallows are left (%d)" % foe._marshmallows().size())
		if step:
			for soft: Node2D in foe._marshmallows():
				main.player.global_position = soft.global_position
				await frames(30)
			check(foe._marshmallows().is_empty(), "you can squash them")
		foe.vitals.kill()
		await frames(3)
		check(foe.vitals.is_dead() == step if is_instance_valid(foe) else step, "it %s" % ("stays down" if step else "gets up again"))
		if not step:
			check(is_equal_approx(foe.vitals.health, foe.vitals.max_health * 0.35) and foe._marshmallows().is_empty(), "with some of its health")
			foe.vitals.kill()
			await frames(3)
			check(main.room.enemies.is_empty(), "but only once")

	# Both of them come at you, and only the real one can be hit.
	foe = await calm("sunday_roast", at(-10, 0), at(-6, 0))
	foe._cooldown = 0.0
	await frames(3)
	check(foe._other.position.distance_to(at(-2, 0)) < 40.0, "the other one is across from you (%s)" % (foe._other.position - at(-2, 0)))
	foe._attacks = 1
	foe._wind_up(0.75)
	foe.state = Enemy.State.CHASE
	await frames(20)
	await shot("trick_sunday_roast")
	check(things(Omen).size() == 1 and full(), "you see it coming")
	await frames(40)
	check(not full(), "from the other side as well")
	# Set its heaps off before it does, and it stands in it.
	foe = await calm("smokehouse", at(-3, 0), at(-6, 0))
	for x: float in [-5.0, -3.0]:
		var heap := Heap.new()
		heap.setup(at(x, 0), main.player, Data.pixels(110), foe._light_heaps)
		foe._put(heap)
	await frames(25)
	health = foe.vitals.health
	main.player.dodge_wait = 0.0
	main.player.global_position = at(-7, 0)
	key(KEY_D, true)
	await tap(KEY_SPACE)
	key(KEY_D, false)
	await frames(8)
	check(foe._burning, "a dash sets them off")
	main.player.global_position = at(8, 5)
	await frames(20)
	await shot("trick_smokehouse")
	await frames(60)
	check(full() and foe.vitals.health < health and foe._heaps().is_empty() and not foe._burning, "which hurts whoever is there")
	# Everything hangs still, and then it doesn't.
	foe = await calm("affogato", at(4, -4), at(-6, 0))
	foe._do_affogato()
	await frames(50)
	await shot("trick_affogato")
	var hanging := things(Shot)
	var spots := hanging.map(func(one: Node2D) -> Vector2: return one.position)
	await frames(10)
	check(hanging.size() >= 12 and full() and hanging.map(func(one: Node2D) -> Vector2: return one.position) == spots, "shots hang in the air (%d)" % hanging.size())
	await frames(85)
	check(not full(), "until they all go on")
	# It bursts wider each time, and there's more after each rest.
	foe = await calm("kimchi", at(4, -4), at(-6, 0))
	foe._burst_jar(at(-6, 0) + Vector2(Data.pixels(125), 0), 0)
	await frames(2)
	check(full(), "out of the first one")
	await frames(50)
	check(not full(), "but not of the second")
	foe._attacks = 2
	foe._finish_attack()
	check(foe._rank == 1, "it ferments while it rests")
	# Slices that miss come back, unless you eat them.
	for eats: bool in [true, false]:
		foe = await calm("leftover_pie", at(4, -4), at(-6, 0))
		foe._do_leftover_pie()
		main.player.global_position = at(-6, 6)
		await frames(120)
		check(foe._slices().size() >= 2, "slices are left (%d)" % foe._slices().size())
		main.player.vitals.health = 50.0
		if eats:
			for slice: Node2D in foe._slices():
				main.player.global_position = slice.global_position
				await frames(3)
			check(foe._slices().is_empty() and main.player.vitals.health > 50.0, "you can eat them")
			continue
		foe._do_leftover_pie()
		await frames(8)
		await shot("trick_leftover_pie")
		check(foe._slices().is_empty() and main.player.vitals.health <= 50.0, "or they come for you")
		var most := 0
		for i in 60:
			await frames(1)
			most = maxi(most, things(Shot).size())
		check(most >= 1 or main.player.vitals.health < 50.0, "as shots (%d)" % most)
	# Two mushrooms, and you choose which one you don't get.
	foe = await calm("foragers_plate", at(4, 0), at(-6, 0))
	foe._do_foragers_plate()
	await frames(25)
	await shot("trick_foragers_plate")
	var mushrooms := things(Leftover)
	check(mushrooms.size() == 2, "two to choose from")
	main.player.global_position = mushrooms[0].global_position
	await frames(3)
	check(things(Leftover).size() == 1, "step on one")
	main.player.global_position = at(-6, 0)
	await frames(75)
	check(things(Leftover).is_empty() and not get_nodes_in_group("shots").is_empty(), "the other one is what you get")


func _test_page_room() -> void:
	var run := main.run
	var cooking := run.cooking
	cooking.known_mixes.clear()
	cooking.pages.clear()
	var plan: FloorPlan = FloorPlan.with_dungeon(main._rng, {}, [])
	while not plan.hide_page(main._rng, "carbonara"):
		plan = FloorPlan.with_dungeon(main._rng, {}, [])
	var cell: Vector2i = plan.dungeon_cells().filter(func(one: Vector2i) -> bool: return plan.rooms[one].kind == FloorPlan.Kind.PAGE)[0]
	var info := plan.rooms[cell]
	var next: Vector2i = plan.way_to(cell)[-2]
	plan.rooms[next].cleared = true
	run.start()
	main._start_plan(plan, next)
	await frames(3)
	var scraps := func() -> int: return main.room.get_children().filter(func(node: Node) -> bool: return node is Scraps and not node.is_queued_for_deletion()).size()
	check(scraps.call() == 1 and not info.is_dangerous() and main.minimap.has_enemies(cell), "scraps in front of a door like any other")
	main.player.global_position = main.room.centre_of((cell - next) * (main.room.HALF - Vector2i.ONE)) - Vector2(cell - next) * 40.0
	await frames(2)
	await shot("page_door")
	main._walk(cell - next)
	await frames(40)
	check(main.here == cell and main.room.enemies.size() == 1 and main.room.enemies[0] is Guardian and "torn page" in main.message.text, "a guardian is in there (%s)" % main.message.text)
	check(not "Carbonara" in main.message.text and main.boss_bar.visible and main.room._art.modulate != Color.WHITE, "in a grey room, and it doesn't say which")
	await shot("page_room")
	var foe: Guardian = main.room.enemies[0]
	check(foe.vitals.max_health == roundf(600.0 * (1.0 + 0.1 * info.depth)), "stronger the deeper it is")
	main.player.global_position = at(-8, 0)
	foe.vitals.kill()
	await frames(20)
	await shot("page_wakes")
	await frames(80)
	var pages := main.room.get_children().filter(func(node: Node) -> bool: return node is TornPage)
	check(pages.size() == 1 and pages[0].recipe == "carbonara" and info.cleared, "it leaves its page")
	check(scraps.call() == 0 and main.room._art.modulate == Color.WHITE, "and the room gets its colors back")
	main.room.leave()
	check(info.drops.any(func(drop: Dictionary) -> bool: return drop.get("page", "") == "carbonara"), "the page waits there")
	main.room.process_mode = Node.PROCESS_MODE_INHERIT
	main.room._active = true
	main.player.global_position = pages[0].global_position
	await frames(6)
	check(cooking.pages.has("carbonara") and "Carbonara" in main.message.text and "First Cookbook" in main.message.text, "touch it to read it (%s)" % main.message.text)
	check(Data.twists.recipes.carbonara.riddle in main.message.text and not "Egg" in main.message.text and not Data.twists.recipes.carbonara.text in main.message.text, "with one ingredient missing")
	check("Carbonara" in main.pack.text(), "the map screen lists it")
	await shot("page_read")
	run.collect("corn:3", 5)
	var again := RunState.new()
	check(SaveFile.restore(again, save) and again.cooking.pages.has("carbonara") and again.cooking.count("corn:3") == 0, "saved at once, without the bag")
	var old := FileAccess.get_file_as_string(save).replace("\"pages\"", "\"tomes\"")
	var file := FileAccess.open(save, FileAccess.WRITE)
	file.store_string(old)
	file.close()
	check("\"tomes\"" in old and SaveFile.restore(again, save) and again.cooking.pages.has("carbonara"), "saves from when they were tomes still count")
	main.player._hurt_safe = 0.0
	main.player.vitals.health = 1.0
	main.player.take_hit(Hit.new(100000.0))
	await frames(130)
	check(cooking.pages.has("carbonara") and not run.in_dungeon, "yours even if you die")
	# Losing to one leaves the page out there.
	check("deviled_egg" in cooking.untold(), "the others can still turn up")
	# Minibosses no longer have one.
	plan = FloorPlan.with_dungeon(main._rng, {}, [])
	cell = plan.dungeon_cells().filter(func(one: Vector2i) -> bool: return plan.rooms[one].kind == FloorPlan.Kind.MINIBOSS)[0]
	run.start()
	main._start_plan(plan, cell)
	await frames(3)
	for enemy in main.room.enemies.duplicate():
		enemy.vitals.kill()
	await frames(3)
	check(main.room.info.cleared and main.room.get_children().all(func(node: Node) -> bool: return node is not TornPage), "a lair has no page")
	# A pressed one has what its recipe needs, if the Spore is strong enough.
	for level: int in [5, 6]:
		plan = FloorPlan.with_dungeon(main._rng, {"level": level, "mods": ["twin"], "rolls": []}, [])
		while not plan.hide_page(main._rng, "sunday_roast"):
			plan = FloorPlan.with_dungeon(main._rng, {"level": level, "mods": ["twin"], "rolls": []}, [])
		cell = plan.dungeon_cells().filter(func(one: Vector2i) -> bool: return plan.rooms[one].kind == FloorPlan.Kind.PAGE)[0]
		run.start()
		main._start_plan(plan, cell)
		await frames(3)
		while not main.room.enemies.is_empty():
			main.room.enemies[0].vitals.kill()
		await frames(3)
		main.room.leave()
		var dropped: Array = main.room.info.drops.map(func(drop: Dictionary) -> String: return drop.get("item", ""))
		check(main.room.info.cleared and ("drumstick:3:heirloom" in dropped) == (level == 6), "level %d (%s)" % [level, dropped])
		main.room.process_mode = Node.PROCESS_MODE_INHERIT
	# Except on the first night.
	plan = FloorPlan.first_night()
	cell = plan.dungeon_cells().filter(func(one: Vector2i) -> bool: return plan.rooms[one].kind == FloorPlan.Kind.MINIBOSS)[0]
	main._start_plan(plan, cell)
	await frames(3)
	while not main.room.enemies.is_empty():
		main.room.enemies[0].vitals.kill()
	await frames(3)
	pages = main.room.get_children().filter(func(node: Node) -> bool: return node is TornPage)
	check(pages.size() == 1 and pages[0].recipe == "deviled_egg", "Beetrice has the first one")
	run.in_dungeon = false


func _test_rumor() -> void:
	var run := main.run
	main.go_to_kitchen("")
	await frames(3)
	run.favor = {"guest": "Oyster", "ingredient": "corn"}
	for quality: int in [1, 2, 3]:
		while run.cooking.remove("corn:%d" % quality):
			pass
	var oyster: Node2D
	for node in main.room.get_children():
		if node.get("title") == "Oyster":
			oyster = node
	main.player.global_position = oyster.global_position + Vector2(0, 40)
	await frames(4)
	await tap(KEY_E)
	check("Bring me 2 Corn" in main.message.text and "You have 0" in main.message.text and not run.rumor, "says what they want (%s)" % main.message.text)
	run.cooking.add("corn:3", 2)
	run.cooking.add("corn:1")
	await frames(2)
	check("give Oyster 2 Corn for a rumor" in main.prompt.text, "the prompt says what it costs (%s)" % main.prompt.text)
	var spot := main.player.position
	await tap(KEY_E)
	await frames(3)
	var hidden := func(plan: FloorPlan) -> int: return plan.rooms.values().filter(func(info: FloorPlan.RoomInfo) -> bool: return info.kind == FloorPlan.Kind.PAGE).size()
	check(run.rumor and run.favor.is_empty() and "torn page behind the left door" in main.message.text, "a rumor (%s)" % main.message.text)
	check(hidden.call(main.plan) == 1 and main.player.position.distance_to(spot) < 2.0, "and it's true")
	check(run.cooking.count("corn:1") == 0 and run.cooking.count("corn:3") == 1, "for the plainest ones")
	var again := RunState.new()
	check(SaveFile.restore(again, save) and again.rumor and again.cooking.count("corn:3") == 1, "all of it saved")
	await tap(KEY_E)
	check("When the captain pulls" in main.message.text, "after that they have their tip again")
	main._on_door_used(FloorPlan.ENTRANCE)
	await frames(30)
	check(not run.rumor and hidden.call(main.plan) == 1, "good for one run")
	run.in_dungeon = false


func _test_kitchen() -> void:
	var cooking := main.run.cooking
	main.go_to_kitchen("")
	cooking.known_mixes.clear()
	main.go_to_kitchen("")
	await frames(3)
	var things := func() -> int: return main.room.get_node("Homely").get_child_count()
	check(things.call() == 0, "a bare kitchen")
	await eat({"main_dish/protein/0": "egg:1", "main_dish/carb/0": "flour:1", "main_dish/extra/0": "cheese:1"})
	check(things.call() == 1, "a mended page brings something back")
	for id: String in Data.twists.recipes:
		cooking.known_mixes[id] = true
	main.go_to_kitchen("")
	await frames(5)
	check(things.call() == 36, "one for each of them")
	await shot("kitchen_full")
	for id: String in Data.story.brings:
		var place: Array = Data.story.brings[id]
		check(main.room.get_children().all(func(node: Node) -> bool: return node.get("title") == null or node.position.distance_to(Vector2(place[1], place[2])) > 30.0), "%s stands in nobody's way" % id)
