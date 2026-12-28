extends "res://tests/scene_test.gd"
## The recipes with exact ingredients, and the recipe book. Torn pages are in test_guardians.gd.
## The recipes that come from a form and flavors are in test_twists.gd. Must print RECIPES OK.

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
const SAVE := "user://test_recipes.json"
const BOUILLABAISSE := {"main_dish/protein/0": "clam:2", "main_dish/topping/0": "fish:1", "main_dish/spice/0": "garlic:1"}
const CARBONARA := {"main_dish/protein/0": "egg:1", "main_dish/carb/0": "flour:1", "main_dish/extra/0": "cheese:1"}
const SHAKSHUKA := {"appetizer/protein/0": "egg:1", "appetizer/topping/0": "tomato:1", "appetizer/spice/0": "paprika:1"}
const CREME_BRULEE := {"dessert/base/0": "egg:1", "dessert/sweetener/0": "sugar:1", "dessert/garnish/0": "chili:1"}
const TRAIL_MIX := {"side/base/0": "almond:1", "side/spice/0": "salt:1", "side/spice/1": "paprika:1"}
const HOT_TODDY := {"drink/liquid/0": "lemon:1", "drink/flavor/0": "ginger:1", "drink/enhancement/0": "honey:1"}


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	await frames(3)
	await _test_bouillabaisse()
	await _test_carbonara()
	await _test_shakshuka()
	await _test_creme_brulee()
	await _test_trail_mix()
	await _test_hot_toddy()
	await _test_book()
	DirAccess.remove_absolute(SAVE)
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
	check("2 / 12" in main.station.book_button.text, "how many you've cooked")
	main.station.book_button.pressed.emit()
	await frames(4)
	await shot("book")
	var book := main.recipe_book
	var all := texts(book)
	check(book.visible and not main.station.visible and paused, "the book opens")
	check(book.pages.size() == 12 and all.count("???") == 6, "twelve pages, six empty (%d)" % all.count("???"))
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
