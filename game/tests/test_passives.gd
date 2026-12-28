extends "res://tests/scene_test.gd"
## What each passive does in a fight, the web in the kitchen, and ingredients with traits.
## Must print PASSIVES OK. "-- --part=fights", "all" and "web" can run at the same time.

const Data := preload("res://scripts/core/data.gd")
const Web := preload("res://scripts/core/web.gd")
const Loot := preload("res://scripts/core/loot.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Shot := preload("res://scripts/game/shot.gd")
const Ghost := preload("res://scripts/game/ghost.gd")
const Pickup := preload("res://scripts/game/pickup.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")

var part := ""
var save := ""


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	save = "user://test_passives_%s.json" % part
	DirAccess.remove_absolute(save)
	await start_game(save)
	Feel.on = shots != ""
	if part in ["", "fights"]:
		main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
		await frames(3)
		await _test_rhythm()
		await _test_close()
		await _test_moving()
		await _test_bridges()
		await _test_middle()
	if part in ["", "all"]:
		main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
		await frames(3)
		await _test_all_at_once()
	if part in ["", "web"]:
		await _test_web_menu()
		await _test_growing()
		await _test_traits()
		await _test_reducing()
		await _test_curing()
	DirAccess.remove_absolute(save)
	finish("PASSIVES")


## Only these, and nothing left of what happened before.
func learn(ids: Array[String], chef: String = "button") -> void:
	await clear_enemy()
	main._clear_shots()
	main.run.cooking.clear_meal()
	main.run.chef = chef
	main.run.paths[chef] = ids
	main.run._grow()
	var player := main.player
	player.attacks.remove_child(player.attacks.passives)
	player.attacks.passives.free()
	player.attacks.passives = preload("res://scripts/game/passives.gd").new()
	player.attacks.passives.setup(player.attacks, player, main.run)
	player.attacks.add_child(player.attacks.passives)
	player.global_position = at(0, 0)
	player.dodge_wait = 0.0
	player._reload = 0.0
	player._secondary_wait = 0.0
	player._hurt_safe = 0.0
	player._safe_left = 0.0
	player.vitals.shield = 0.0
	player.vitals.heal(1000.0)
	await frames(2)


## Too tough to die, and it does nothing.
func sandbag(x: float, y: float = 0.0) -> Enemy:
	var enemy := still_enemy(at(x, y))
	enemy.vitals.max_health = 100000.0
	enemy.vitals.health = 100000.0
	return enemy


func attack(dish: String, target: Vector2) -> void:
	main.player.aim_direction = main.player.global_position.direction_to(target)
	main.player._attack(dish)


## What one attack does to it, once everything has landed. Then it goes back to where it was.
func damage_of(dish: String, enemy: Enemy, wait: int = 30, stays: bool = true) -> float:
	var before := enemy.vitals.health
	var home := enemy.global_position
	await aim_at(enemy)  # what happens twice goes where the mouse is
	attack(dish, enemy.global_position)
	await frames(wait)
	if not is_instance_valid(enemy):
		return before
	if stays:
		enemy.global_position = home
	return before - enemy.vitals.health


func shoot_at_player(from: Vector2) -> Shot:
	var foe := sandbag(12, 7)
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(foe, Vector2.LEFT, Hit.new(5.0), 1, 3000, 2)
	shot.position = from
	main.room.get_parent().add_child(shot)
	return shot


func dash(code: Key, wait: int = 14) -> void:
	key(code, true)
	await tap(KEY_SPACE)
	key(code, false)
	await frames(wait)


func hit_player(amount: float = 5.0) -> void:
	main.player._hurt_safe = 0.0
	main.player.take_hit(Hit.new(amount))


func normal() -> float:
	return main.run.weapon_damage("main_dish")


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.6


func _test_rhythm() -> void:
	main.run.home_secondary = "rolling_pin"
	main.run.hold("rolling_pin")
	await learn(["encore"])
	var enemy := sandbag(4)
	var done: Array[float] = []
	for i in 6:
		done.append(await damage_of("main_dish", enemy, 40))
	check(near(done[3], normal()) and near(done[4], normal() * 2.0) and near(done[5], normal()), "Encore: the fifth happens twice (%s)" % [done])
	await shot("encore")

	await learn(["tempo"])
	enemy = sandbag(4)
	for i in 12:
		attack("main_dish", enemy.global_position)
		await frames(20)
	check(is_equal_approx(main.player.attacks.passives.pace(), 1.3), "Tempo: up to 30%% faster (%s)" % main.player.attacks.passives.pace())
	hit_player()
	check(main.player.attacks.passives.pace() == 1.0, "until you're hurt")
	attack("main_dish", enemy.global_position)
	await frames(30)
	check(main.player.attacks.passives.pace() > 1.0, "and it starts again")
	await frames(200)
	check(main.player.attacks.passives.pace() == 1.0, "and a pause ends it")

	await learn(["rest"])
	enemy = sandbag(4)
	await frames(65)
	check(main.player.attacks.passives.is_charged(), "Pause: the weapon shows it")
	var first := await damage_of("main_dish", enemy)
	var second := await damage_of("main_dish", enemy)
	check(near(first, normal() * 2.0) and near(second, normal()), "Pause: twice the damage, once (%s, %s)" % [first, second])

	await learn(["offbeat"])
	attack("main_dish", at(5, 0))
	var full: float = main.player._reload
	attack("appetizer", at(5, 0))
	var waits: Array[float] = []
	for i in 4:
		attack("main_dish", at(5, 0))
		waits.append(main.player._reload)
	check(is_equal_approx(waits[0], full / 2.0) and is_equal_approx(waits[2], full / 2.0) and waits[3] == full, "Offbeat: three quick ones (%s)" % [waits])
	await frames(40)

	await learn(["chorus"])
	var others: Array[Enemy] = [sandbag(-3), sandbag(1.5, 2.6), sandbag(-1.5, -2.6)]
	for i in 5:
		attack("main_dish", at(0, -8))
		await frames(2)
	await frames(40)
	check(others.all(func(one: Enemy) -> bool: return near(lost(one), normal() / 2.0)), "Chorus: small shots all around (%s)" % [others.map(lost)])

	await learn(["downbeat"])
	enemy = sandbag(4)
	for i in 3:
		await damage_of("main_dish", enemy, 25)
	check(not enemy.is_stunned(), "Downbeat: not after three")
	await damage_of("main_dish", enemy, 25)
	check(enemy.is_stunned(), "but after four")
	var other := sandbag(-4)
	for one: Enemy in [enemy, other, enemy, other, enemy, other]:
		one._stunned_left = 0.0
		await damage_of("main_dish", one, 25)
	check(not enemy.is_stunned() and not other.is_stunned(), "in a row")

	await learn(["finale"])
	enemy = still_enemy(at(4, 0))
	enemy.vitals.health = 1.0
	main.player._secondary_wait = 5.0
	await damage_of("main_dish", enemy)
	check(main.player._secondary_wait == 0.0, "Finale: the secondary is ready after a kill")


func _test_close() -> void:
	await learn(["swat"])
	var enemy := sandbag(1.5)
	var one := shoot_at_player(at(1.0, 1.0))
	var far := shoot_at_player(at(5.0, 5.0))
	await damage_of("main_dish", enemy, 8)
	check(not is_instance_valid(one) and is_instance_valid(far), "Swat: shots near you fall")
	await learn(["swat"])
	enemy = sandbag(5)
	one = shoot_at_player(at(1.0, 1.0))
	await damage_of("main_dish", enemy, 20)
	check(is_instance_valid(one), "but not with a hit from afar")

	await learn(["first_bite"])
	enemy = sandbag(1.5)
	await damage_of("main_dish", enemy, 5)
	check(enemy.is_stunned(), "First Bite")
	enemy._stunned_left = 0.0
	await damage_of("main_dish", enemy, 5)
	check(not enemy.is_stunned(), "only the first")
	var boss := main.room.spawn_enemy("baron", Vector2(60, 0), 1.0)
	boss.asleep = 100.0
	await damage_of("main_dish", boss, 5)
	check(not boss.is_stunned(), "and no miniboss")

	await learn(["crust"])
	for i in 6:
		enemy = still_enemy(at(1.5, 0))
		enemy.vitals.health = 1.0
		await damage_of("main_dish", enemy, 8)
		check(is_equal_approx(main.player.vitals.shield, minf(5.0 * (i + 1), 20.0)), "Crust: a shield of %s" % main.player.vitals.shield)

	await learn(["shoulder"])
	enemy = sandbag(1.5)
	var from := enemy.global_position.x
	await damage_of("main_dish", enemy, 25, false)
	check(enemy.global_position.x > from + 60.0, "Shoulder: it slides (%.0f)" % (enemy.global_position.x - from))
	await learn(["shoulder"])
	main.player.global_position = at(15.8, 0)
	enemy = sandbag(17.6)
	var hurt := await damage_of("main_dish", enemy, 25)
	check(near(hurt, normal() + main.run.stat("attack_damage") * 2.0), "and a wall hurts (%s)" % hurt)

	await learn(["payback"])
	enemy = sandbag(4)
	hit_player()
	var first := await damage_of("main_dish", enemy)
	var second := await damage_of("main_dish", enemy)
	check(near(first, normal() * 3.0) and near(second, normal()), "Payback: one strong hit (%s, %s)" % [first, second])

	await learn(["stand"])
	enemy = sandbag(1.5)
	await frames(65)
	var health := main.player.vitals.health
	from = enemy.global_position.x
	await shot("stand_firm")
	hit_player()
	await frames(12)
	check(main.player.vitals.health == health and enemy.global_position.x > from + 40.0, "Stand Firm: no damage, and it's thrown back")
	hit_player()
	check(main.player.vitals.health < health, "but not again right away")

	await learn(["hot_plate"])
	enemy = sandbag(1.2)
	var away := sandbag(4)
	await frames(40)
	check("fire" in enemy.vitals.active_effects() and away.vitals.active_effects().is_empty(), "Hot Plate: only those next to you burn")


func _test_moving() -> void:
	await learn(["flourish"])
	var enemy := sandbag(4)
	await dash(KEY_W)
	main.player.global_position = at(0, 0)
	var first := await damage_of("main_dish", enemy, 40)
	var second := await damage_of("main_dish", enemy, 40)
	check(near(first, normal() * 1.6) and near(second, normal()), "Flourish (%s, %s)" % [first, second])

	await learn(["stride"])
	enemy = sandbag(6)
	var beside := sandbag(6.9, 0.6)
	key(KEY_S, true)
	await frames(30)
	key(KEY_S, false)
	key(KEY_W, true)
	await frames(55)
	key(KEY_W, false)
	await frames(2)
	check(main.player.attacks.passives.is_charged(), "Stride: eight tiles")
	main.player.global_position = at(2, 0)
	attack("main_dish", enemy.global_position)
	await frames(15)
	check(near(lost(beside), main.run.stat("attack_damage") * 1.5), "Stride: it explodes (%s)" % lost(beside))

	await learn(["slipstream"])
	key(KEY_W, true)
	await tap(KEY_SPACE)
	check(main.player.dodge_wait > 0.0, "a dash")
	main.player.take_hit(Hit.new(5.0))
	check(main.player.dodge_wait == 0.0, "Slipstream: ready again")
	key(KEY_W, false)
	await frames(20)

	await learn(["tailwind"])
	enemy = still_enemy(at(3, 0))
	enemy.vitals.health = 1.0
	main.player.dodge_wait = 1.0
	await damage_of("main_dish", enemy, 15)
	check(main.player.dodge_wait == 0.0 and is_equal_approx(main.player._haste(), 1.25), "Tailwind")

	await learn(["landing"])
	enemy = sandbag(0.8, -3.2)
	await dash(KEY_W, 25)
	check(near(lost(enemy), main.run.stat("attack_damage") * 0.5), "Landing (%s)" % lost(enemy))

	await learn(["opening"])
	enemy = sandbag(0, -1.5)
	await dash(KEY_W)
	first = await damage_of("main_dish", enemy)
	second = await damage_of("main_dish", enemy)
	check(near(first, normal() * 2.0) and near(second, normal()), "Opening (%s, %s)" % [first, second])

	await learn(["second_step"])
	await dash(KEY_W)
	check(main.player.dodge_wait == 0.0, "Second Step: another one")
	await dash(KEY_S, 0)
	check(main.player.dodge_wait > 1.5, "then a long wait (%s)" % main.player.dodge_wait)
	await frames(20)


func _test_bridges() -> void:
	await learn(["waltz"])
	await dash(KEY_W)
	await dash(KEY_S)
	main.player.dodge_wait = 1.0
	check(main.player.attacks.passives.beats() == [2, 5], "Waltz: a dash counts as two (%s)" % [main.player.attacks.passives.beats()])
	for i in 3:
		attack("main_dish", at(8, 0))
	check(main.player.dodge_wait == 0.0 and main.player.attacks.passives.beats() == [0, 5], "and the fifth readies the dash")

	await learn(["quickstep"])
	key(KEY_W, true)
	await tap(KEY_SPACE)
	attack("main_dish", at(8, 0))
	check(main.player._reload == 0.0, "Quickstep: ready at once")
	attack("main_dish", at(8, 0))
	check(main.player._reload > 0.0, "once per dash")
	key(KEY_W, false)
	await frames(20)

	await learn(["swing_time"])
	var enemy := sandbag(4)
	key(KEY_W, true)
	await tap(KEY_SPACE)
	main.player.take_hit(Hit.new(5.0))
	key(KEY_W, false)
	await frames(20)
	main.player.global_position = at(0, 0)
	var done: Array[float] = []
	for i in 4:
		done.append(await damage_of("main_dish", enemy, 40))
	check(near(done[0], normal() * 1.5) and near(done[2], normal() * 1.5) and near(done[3], normal()), "Swing Time (%s)" % [done])

	await learn(["draft"])
	var one := shoot_at_player(at(0.5, -1.5))
	await dash(KEY_W)
	check(not is_instance_valid(one), "Draft")

	await learn(["bowling"])
	enemy = sandbag(0.4, -1.5)
	var from := enemy.global_position.x
	await dash(KEY_W, 20)
	check(near(lost(enemy), main.run.stat("attack_damage")) and enemy.global_position.x > from + 20.0, "Bowling (%s, %.0f)" % [lost(enemy), enemy.global_position.x - from])

	await learn(["nibble"])
	enemy = sandbag(1.5, -3)
	main.player.vitals.health = 50.0
	await dash(KEY_W)
	await damage_of("main_dish", enemy, 10)
	await damage_of("main_dish", enemy, 10)
	check(main.player.vitals.health == 53.0, "Nibble (%s)" % main.player.vitals.health)

	await learn(["backhand"])
	enemy = sandbag(-3)
	for i in 2:
		attack("main_dish", at(8, 0))
		await frames(25)
	check(near(lost(enemy), normal() * 0.6), "Backhand (%s)" % lost(enemy))

	await learn(["tenderize"])
	enemy = sandbag(1.6)
	done.clear()
	for i in 6:
		done.append(await damage_of("main_dish", enemy, 25))
	check(near(done[0], normal()) and near(done[1], normal() * 1.15) and near(done[5], normal() * 1.6), "Tenderize (%s)" % [done])

	await learn(["gong"])
	enemy = sandbag(-1.5)
	for i in 5:
		attack("main_dish", at(8, 0))
	await frames(5)
	check(near(lost(enemy), main.run.stat("attack_damage")), "Gong (%s)" % lost(enemy))
	await shot("gong")


func _test_middle() -> void:
	await learn(["slow_cooker"])
	await eat({"main_dish/protein/0": "clam:3"})
	var form: String = main.run.cooking._active.main_dish.forms.keys()[0]
	var slow := main.run.twist("main_dish", form)
	var plain: Array[bool] = []
	for i in 6:
		plain.append(main.player._use("main_dish"))
		await frames(3)
	check(plain == [true, true, false, true, true, false], "Slow Cooker: every third (%s)" % [plain])
	main.run.paths.button = []
	main.run._grow()
	check(slow > main.run.twist("main_dish", form), "and it goes further (%s, %s)" % [slow, main.run.twist("main_dish", form)])
	check(slow > float(Data.twist(form).limit) or slow > main.run.twist("main_dish", form) * 1.4, "a lot")

	await learn(["one_pot"])
	await eat({"main_dish/protein/0": "clam:2", "main_dish/spice/0": "chili:2", "appetizer/protein/0": "egg:3"})
	check(main.run.twist("appetizer", form) == main.run.twist("main_dish", form) and main.run.twist("appetizer", form) > 0.0, "One Pot: the Main Dish for both")
	check(main.run.cooking.flavors("appetizer") == main.run.cooking.flavors("main_dish"), "flavors too")

	await learn(["raw_food"])
	await eat({"main_dish/protein/0": "clam:2", "drink/liquid/0": "lemon:2"})
	var raw := main.run.twist("main_dish", form)
	check(main.run.potions == 0, "Raw Food: no potions")
	main.run.paths.button = []
	main.run._grow()
	check(raw > main.run.twist("main_dish", form) and main.run.potions > 0, "one level more (%s, %s)" % [raw, main.run.twist("main_dish", form)])


## Everything together with every weapon and a full meal, in the middle of a crowd. Mostly looks for errors.
func _test_all_at_once() -> void:
	var meal := {"main_dish/protein/0": "egg:3", "main_dish/spice/0": "salt:3", "main_dish/topping/0": "fish:3", "appetizer/protein/0": "crab:3", "appetizer/spice/0": "chili:3", "dessert/base/0": "egg:3"}
	var secondaries: Array = Data.weapons.keys().filter(Data.is_secondary)
	for chef: String in Data.chefs:
		var ids: Array[String] = []
		ids.assign(Data.passives.passives.keys())
		for i in secondaries.size():
			if chef != "button" and i % 2 == Data.chefs.keys().find(chef) % 2:
				continue  # each secondary with some chefs is enough
			await learn(ids, chef)
			main.run.hold(secondaries[i])
			for slot: String in meal:
				main.run.cooking.add(meal[slot], 1)
			await eat(meal)
			var crowd: Array[Enemy] = []
			for j in 6:
				var spot := Vector2.from_angle(TAU * j / 6.0) * 2.5
				crowd.append(sandbag(spot.x, spot.y) if j % 2 == 0 else still_enemy(at(spot.x, spot.y)))
			for step in 6:
				main.player._reload = 0.0
				attack("main_dish", at(3, 0))
				if not is_instance_valid(main.player._lid):
					attack("appetizer", at(3, 0))
				await dash([KEY_A, KEY_D, KEY_W, KEY_S][step % 4], 10)
			await frames(20)
			check(crowd.any(func(one: Variant) -> bool: return not is_instance_valid(one) or lost(one) > 50.0), "%s with the %s fights with everything" % [chef, secondaries[i]])
			check(get_nodes_in_group("shots").size() < 400, "and it doesn't get out of hand (%d)" % get_nodes_in_group("shots").size())
	await shot("everything")


func _test_web_menu() -> void:
	main.run.deeds = 60
	var points := main.run.passive_points()
	check(points >= 3, "some points (%d)" % points)
	var knot: Node2D = main.room.get_node("WebKnot")
	main.player.global_position = knot.global_position + Vector2(0, 30)
	await frames(4)
	check("the web" in main.prompt.text and str(points) in main.prompt.text, "the prompt says how many (%s)" % main.prompt.text)
	await shot("web_knot")
	await tap(KEY_E)
	var menu := main.web_menu
	check(menu.visible and paused, "E opens the web")
	await frames(3)
	await point_at(menu.knots.encore.get_global_rect().get_center())
	check(menu.shown == "encore" and menu._text.text == Data.passives.passives.encore.text, "pointing tells what it does")
	await click(MOUSE_BUTTON_LEFT)
	await frames(2)
	check(main.run.path() == ["encore"], "a click learns it")
	await point_at(menu.knots.chorus.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(2)
	check(not main.run.has_passive("chorus"), "but nothing far away")
	await point_at(menu.knots.tempo.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(2)
	check(main.run.has_passive("tempo"), "then the next")
	await shot("web")
	await point_at(menu.knots.encore.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(2)
	check(main.run.has_passive("encore"), "one that others hang on stays")
	check(menu.knots.size() == 33, "all 33 are there")
	var boxes: Array[Rect2] = []
	for id: String in menu.knots:
		var box: Rect2 = menu.knots[id].get_global_rect()
		check(Rect2(0, 0, 860, 720).encloses(box), id + " is on the screen")
		check(not boxes.any(func(other: Rect2) -> bool: return other.intersects(box)), id + " has its own place")
		boxes.append(box)
	await tap(KEY_ESCAPE)
	check(not menu.visible and not paused, "Esc closes it")
	var other := RunState.new()
	check(SaveFile.restore(other, save) and other.path() == ["encore", "tempo"] and other.deeds == 60, "and it's saved")
	main.run.choose_chef("enoki")
	check(main.run.path().is_empty() and main.run.points_left() == main.run.passive_points(), "every chef has their own path")
	main.run.choose_chef("button")
	main.run.paths.button = ["encore", "tempo", "offbeat"]
	main.run.forget_all()
	check(main.run.points_left() == main.run.passive_points(), "and can start over")


func _test_growing() -> void:
	main._start_run()
	main._walk(FloorPlan.ENTRANCE)
	await frames(40)
	var deeds := main.run.deeds
	main.run.did("room")
	check(main.run.deeds == deeds + 1, "rooms count")
	deeds = main.run.deeds
	var room_info: FloorPlan.RoomInfo = main.room.info
	room_info.cleared = true
	main.room.cleared.emit()
	check(main.run.deeds == deeds + 1, "a cleared one")
	room_info.refilled = true
	main.room.cleared.emit()
	check(main.run.deeds == deeds + 1, "but not one that filled up again")
	var path := main.run.path()
	main.run.die(main._rng)
	check(main.run.deeds == deeds + 1 and main.run.path() == path, "dying keeps it")
	main.go_to_kitchen("")
	await frames(3)


func _test_traits() -> void:
	var run := main.run
	run.in_dungeon = true
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	await frames(2)
	await clear_enemy()
	run.in_dungeon = true
	var pickup: Pickup = main.room._add_pickup("egg:3:smoked", Vector2(100, 0))
	await frames(4)
	await shot("trait_pickup")
	main.player.position = pickup.get_parent().position + pickup.position
	await frames(6)
	check(run.bag.get("egg:3:smoked", 0) == 1 and "smoked" in run.traits_found, "a trait stays on what you pick up")
	check("Smoked" in main.message.text, "and the first is news (%s)" % main.message.text)
	main.player.position = main.room.position + Vector2(-200, 100)
	main.room.rules.level = 6
	main.room._offer_traits(Data.pantry())
	await frames(3)
	var offered := main.room.get_children().filter(func(node: Node) -> bool: return node is Pickup and not node.rivals.is_empty())
	check(offered.size() == 3 and offered.all(func(one: Pickup) -> bool: return Data.trait_of(one.item) != ""), "a boss Spore offers three")
	await shot("trait_offer")
	main.player.global_position = offered[1].global_position
	await frames(6)
	check(main.room.get_children().filter(func(node: Node) -> bool: return node is Pickup).is_empty() and run.bag_size() == 2, "and you take one")
	run.bag.clear()
	run.in_dungeon = false
	main.go_to_kitchen("")
	await frames(3)
	run.cooking.clear_meal()
	run.cooking.stock.clear()
	for item: String in ["egg:3", "egg:2", "egg:3:smoked", "egg:3:heirloom", "egg:3:wild"]:
		run.cooking.add(item)
	await toggle_station()
	main.station.select("main_dish/protein/0")
	await frames(3)
	check(main.station.choice_list.get_child(0).item.count(":") == 2, "in the station, traits come first")
	check(main.station.choice_list.get_children().any(func(card: Node) -> bool: return card.extra.visible and "Heat" in card.extra.text), "and say what they do")
	await shot("trait_station")
	await toggle_station()


func _test_reducing() -> void:
	var c := main.run.cooking
	c.stock.clear()
	c.add("egg:1", 7)
	c.add("chili:3", 1)
	c.reducing = false
	main._start_run()
	main.go_to_kitchen("")
	main.room.info.kind = FloorPlan.Kind.MINIBOSS
	main._on_room_cleared()
	check(c.reducing and "three of a kind" in main._end_night(), "beating a miniboss teaches it, and you're told at home")
	main.run.in_dungeon = false
	main.go_to_kitchen("")
	await frames(3)
	await toggle_station()
	main.station.select("main_dish/protein/0")
	await frames(3)
	var card: Node = main.station.choice_list.get_child(0)
	check(card.reduce_button != null and "> 1" in main.station._choice_note.text, "a card says when there's enough")
	await shot("reducing")
	await point_at(card.reduce_button.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)
	check(c.count("egg:1") == 4 and c.count("egg:2") == 1 and c.slotted.is_empty(), "a click on it cooks three down, and doesn't put it in (%s)" % c.stock)
	await toggle_station()


func _test_curing() -> void:
	var run := main.run
	check(main.room.get_node_or_null("CuringTable") == null, "no table yet")
	run.boss_level = 5
	run.cooking.stock.clear()
	for item: String in ["egg:3", "salt:3", "clam:3"]:
		run.cooking.add(item, 4)
	run.spores.assign([{"level": 6, "mods": ["twin"]}, {"level": 8, "mods": ["volatile", "overgrown", "famine"]}, {"level": 3, "mods": ["twin"]}])
	main.go_to_kitchen("")
	await frames(3)
	main.player.global_position = main.room.get_node("CuringTable").global_position + Vector2(0, 26)
	await frames(6)
	check("Curing" in main.prompt.text, "then it's there (%s)" % main.prompt.text)
	await shot("curing_table")
	await tap(KEY_E)
	await frames(3)
	var menu := main.curing_menu
	check(menu.visible and paused and menu.food_list.get_child_count() == 3 and menu.spore_list.get_child_count() == 2 and menu.cure_button.disabled, "E opens it")
	await point_at(menu.food_list.get_child(0).get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)
	await point_at(menu.spore_list.get_child(1).get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)
	var words := "\n".join(menu.trait_list.get_children().map(func(node: Node) -> String: return node.text))
	check("Smoked" in words and "Wild" in words and "???" in words and "Fermented" not in words, "it says what could come out, but not the secret (%s)" % words)
	await shot("curing")
	await point_at(menu.cure_button.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)
	check(Data.trait_of(menu.made) != "" and run.cooking.count(menu.made) == 1 and run.spores.size() == 2, "and makes it (%s)" % menu.made)
	await shot("cured")
	var other := RunState.new()
	SaveFile.restore(other, save)
	check(other.cooking.count(menu.made) == 1 and other.spores.size() == 2, "saved at once")
	await tap(KEY_ESCAPE)
	check(not menu.visible and not paused, "Esc closes it")
