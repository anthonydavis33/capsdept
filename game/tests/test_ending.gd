extends "res://tests/scene_test.gd"
## Your own page, the Host who takes it, and the Long Table. Must print ENDING OK.
## "-- --part=page", "host", "recipes" or "table" does only that.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Feel := preload("res://scripts/game/feel.gd")
const OwnPage := preload("res://scripts/core/own_page.gd")
const OwnGuardian := preload("res://scripts/game/own_guardian.gd")
const LoosePage := preload("res://scripts/game/loose_page.gd")
const LongTable := preload("res://scripts/game/long_table.gd")
const BossDoor := preload("res://scripts/game/boss_door.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const BlankPage := preload("res://scripts/game/blank_page.gd")
var SAVE := "user://test_ending_save_%d.json" % OS.get_process_id()

var page := OwnPage.make("side", ["mushroom", "corn", "salt"], "smokehouse", "popcorn")


func _run() -> void:
	var part := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	page = _some_page("smokehouse", "popcorn")
	if part in ["", "page"]:
		_test_rules()
		await _test_writing()
		await _test_trying()
	if part in ["", "host"]:
		await _test_host()
	if part == "" or part.begins_with("recipes"):
		await _test_every_recipe(part.trim_prefix("recipes"))
	if part in ["", "table"]:
		await _test_table()
	DirAccess.remove_absolute(SAVE)
	finish("ENDING")


## Two recipes in a Side of three ingredients that aren't a recipe by themselves.
func _some_page(first: String, second: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	while true:
		var one := OwnPage.sample(rng)
		one = OwnPage.make(one.dish, one.ingredients, first, second)
		if one.dish == "side":
			return one
	return {}


func _mend_all() -> void:
	for id: String in Data.twists.recipes:
		main.run.cooking.known_mixes[id] = true


func _cook(own: Dictionary) -> void:
	var cooking := main.run.cooking
	for id: String in own.ingredients:
		cooking.add(id + ":1", 2)
	check(cooking.place_combo({"dish": own.dish, "ingredients": own.ingredients}), "%s fits" % own.name)
	cooking.eat()


func _test_rules() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	check(Data.own_page.half.keys().size() == Data.twists.recipes.size() and Data.twists.recipes.keys().all(func(id: String) -> bool: return Data.own_page.half.has(id)), "every recipe has a half")
	for id: String in Data.own_page.half:
		for key: String in Data.own_page.half[id]:
			check(key in ["every", "plain"] or (Data.twists.recipes[id].has(key) and Data.twists.recipes[id][key] != Data.own_page.half[id][key]), "%s: half of its %s" % [id, key])
	check(not c.can_write() and c.write(page) != "" and c.taken.is_empty(), "not before the book is whole")
	for id: String in Data.twists.recipes:
		c.known_mixes[id] = true
	check(OwnPage.problem(OwnPage.make("main_dish", ["tomato", "onion", "garlic"], "curry", "mole"), []) == "That is Ratatouille already.", "not one there is already")
	check(OwnPage.problem(OwnPage.make(page.dish, page.ingredients, "curry", "curry"), []) != "" and OwnPage.problem(OwnPage.make(page.dish, page.ingredients.slice(0, 2), "curry", "mole"), []) != "", "two recipes, three ingredients")
	check(c.write(page) == "" and c.taken == page and not c.can_write(), "written, and gone")
	_eat_in(c, page)
	check(c.own.is_empty() and not c.has_mix("appetizer", "smokehouse"), "without the page it's only food")
	c.win_page()
	check(c.taken.is_empty() and c.own_pages.size() == 1 and OwnPage.problem(page, c.own_pages) != "", "won back, and nobody writes it twice")
	_eat_in(c, page)
	check(c.has_mix("appetizer", "smokehouse") and c.has_mix("main_dish", "popcorn") and c.twist("main_dish", "burst") > 0.0, "it does both, where they belong (%s)" % [c.meal_names()])
	check(c.recipe("smokehouse").damage == 1.6 and c.recipe("popcorn").damage == 0.4 and Data.twists.recipes.popcorn.damage == 0.8, "one of them at half strength")
	check(c.served_dishes() == (["side"] as Array[String]), "only what you cooked can be sent back (%s)" % [c.served_dishes()])
	c.send_back("side")
	check(not c.has_mix("appetizer", "smokehouse") and c.twist("main_dish", "burst") == 0.0, "and then all of it is gone")
	c.serve_again("side")
	SaveFile.store(run, SAVE + "2", true)
	var again := RunState.new()
	run.host_wins = 2
	run.longest_table = 7
	c.taken = _some_page("mole", "curry")
	SaveFile.store(run, SAVE + "2", true)
	SaveFile.restore(again, SAVE + "2")
	DirAccess.remove_absolute(SAVE + "2")
	check(again.cooking.own_pages == c.own_pages and again.cooking.taken == c.taken and again.host_wins == 2 and again.longest_table == 7 and again.cooking.has_mix("appetizer", "smokehouse"), "all of it saved")
	c.clear_meal()
	check(c.own.is_empty() and not c.has_mix("main_dish", "popcorn"), "over with the meal")
	c.hold_page(page)
	check(c.has_mix("main_dish", "popcorn"), "in your hands it works without cooking")
	c.hold_page({})
	check(not c.has_mix("main_dish", "popcorn"), "until you let go")
	# Every recipe, as either half.
	for id: String in Data.twists.recipes:
		var other := "mole" if id != "mole" else "curry"
		for own: Dictionary in [_some_page(id, other), _some_page(other, id)]:
			c.own_pages.assign([own])
			_eat_in(c, own)
			var dish: String = Data.twists.recipes[id].get("dish", "main_dish")
			check(c.has_mix(dish, id), "%s works from a Side" % id)
			check((c.recipe(id) != Data.twists.recipes[id]) == (own.second == id and not Data.own_page.half[id].is_empty()), "%s at the right strength" % id)
	# Half a Leftover Pie.
	c.own_pages.assign([_some_page("curry", "leftover_pie")])
	c.clear_meal()
	c.add("clam:3")
	c.place("clam:3", "main_dish/protein/0")
	c.eat()
	_eat_in(c, c.own_pages[0])
	check(c.meal.get("main_dish/protein/0") == "clam:1", "a plain dish from last time (%s)" % c.meal)


func _eat_in(c: RefCounted, own: Dictionary) -> void:
	for id: String in own.ingredients:
		c.add(id + ":1")
	c.place_combo({"dish": own.dish, "ingredients": own.ingredients})
	c.eat()


func _test_writing() -> void:
	var book := main.recipe_book
	var cooking := main.run.cooking
	await toggle_station()
	main.station.book_button.pressed.emit()
	await frames(3)
	check(book.sheets() < 4, "no blank page yet")
	_mend_all()
	main.run.critic_wins = 1
	book.open()
	while book.sheet != book.sheets() - 1:
		book.turn_button.pressed.emit()
	await frames(4)
	var blank: BlankPage = book.blank
	check(blank != null and blank.write_button.disabled, "the last page is blank")
	blank.dish_buttons[page.dish].pressed.emit()
	for id: String in page.ingredients:
		blank.ingredient_buttons[id].pressed.emit()
	check(blank.ingredient_buttons.values().filter(func(button: Button) -> bool: return not button.disabled).size() == 3, "three is all there is room for")
	blank.recipe_buttons.smokehouse.pressed.emit()
	blank.recipe_buttons.popcorn.pressed.emit()
	await frames(3)
	await shot("blank_page")
	check(blank.page() == page and not blank.write_button.disabled, "ready to write (%s)" % blank.page())
	check(blank.get_global_rect().end.y <= book.size.y and blank.write_button.get_global_rect().end.y <= book.size.y, "and it fits (%s)" % blank.get_global_rect().end)
	blank.write_button.pressed.emit()
	check(cooking.taken.is_empty(), "it asks first")
	blank.write_button.pressed.emit()
	await frames(4)
	check(cooking.taken == page and book.blank.write_button.get_parent() == null, "and then the Host has it")
	await shot("page_taken")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	var again := RunState.new()
	check(SaveFile.restore(again, SAVE) and again.cooking.taken == page, "saved at once")


## F9 in practice, and all of the last page with a controller.
func _test_trying() -> void:
	var before := SAVE.get_basename() + "_before_ending.json"
	var run := main.run
	run.cooking.known_mixes.clear()
	run.cooking.taken = {}
	main._try_ending()
	check(not run.cooking.is_whole() and not FileAccess.file_exists(before), "F9 asks first")
	main._try_ending()
	check(run.cooking.can_write() and FileAccess.file_exists(before), "then mends it all, and keeps the old save")
	var old := RunState.new()
	check(SaveFile.restore(old, before) and not old.cooking.is_whole(), "as it was")
	DirAccess.remove_absolute(before)
	await toggle_station()
	main.station.book_button.pressed.emit()
	while main.recipe_book.sheet != main.recipe_book.sheets() - 1:
		main.recipe_book.turn()
	Pad.used = true
	await frames(8)
	var cursor: PadCursor = main.recipe_book.get_children().back()
	var blank: BlankPage = main.recipe_book.blank
	var reached: Array[Control] = [main.recipe_book.close_button]
	var i := 0
	while i < reached.size():
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			cursor.current = reached[i]
			cursor.move(way)
			if cursor.current != null and cursor.current not in reached:
				reached.append(cursor.current)
		i += 1
	var wanted: Array = blank.dish_buttons.values() + blank.ingredient_buttons.values() + blank.recipe_buttons.values()
	check(wanted.all(func(button: Button) -> bool: return button.disabled or button in reached), "a controller gets to every button")
	cursor._go_to(blank.recipe_buttons.mole)
	cursor.press()
	await frames(8)
	check(blank.first == "mole" and cursor.current == blank.recipe_buttons.mole, "and stays where it was")
	Pad.used = false
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)


func _enter_host() -> OwnGuardian:
	main.player.position = at(0, -7.5)
	await frames(2)
	check("face the Host" in main.prompt.text, "the door says who waits (%s)" % main.prompt.text)
	await tap(KEY_E)
	if main.room.info.kind != FloorPlan.Kind.BOSS:
		await tap(KEY_E)  # hungry
	await frames(25)
	return main.room.enemies[0]


func _test_host() -> void:
	var run := main.run
	_mend_all()
	run.cooking.taken = page
	run.cooking.own_pages.clear()
	main.go_to_kitchen("")
	await frames(3)
	check(main.room.get_children().all(func(node: Node) -> bool: return node is not LongTable), "no table yet")
	var host := await _enter_host()
	check(host is OwnGuardian and host.is_host and host.page == page and main.room.rules.level == 5 and host.vitals.max_health > 3400.0, "the Host has your page")
	check(main.status.level == 5, "and shows how strong they are")
	check(main.boss_bar.boss == host and page.name in host.title(), "and their name on the bar")
	main.player.vitals.max_health = 100000.0
	main.player.vitals.health = 100000.0
	var seen := {}
	for i in 1500:
		await frames(1)
		if host.state == Enemy.State.WINDUP:
			if not seen.has(host.recipe):
				await shot("host_" + host.recipe)
			seen[host.recipe] = host._damage
		if not host.has_page:
			break
	check(seen.keys() == ["smokehouse", "popcorn", "course"] and seen.popcorn < seen.smokehouse * 0.6, "first, half, and the ingredients (%s)" % seen)
	check(not host.has_page and host.state == Enemy.State.DIZZY and host.loose != null, "too tired to hold it")
	await frames(35)
	check(host.loose.state == LoosePage.State.LYING and main.room.floor_box.has_point(main.room.to_local(host.loose.global_position)), "it lies on the floor")
	await shot("host_drops_it")
	main.player.global_position = host.loose.global_position
	await frames(3)
	check(host.loose.state == LoosePage.State.HELD and run.cooking.has_mix("appetizer", "smokehouse") and run.cooking.has_mix("main_dish", "popcorn"), "yours, and it works")
	await shot("host_page_held")
	main.player.vitals.max_health = 100000.0  # a new page is a new meal, so it's back to normal
	main.player.vitals.health = 100000.0
	seen.clear()
	for i in 640:
		await frames(1)
		if host.state == Enemy.State.WINDUP:
			seen[host.recipe] = true
	check(seen.keys() == ["course"] and run.cooking.has_mix("main_dish", "popcorn"), "meanwhile only ingredients (%s)" % seen)
	await frames(80)
	check(host.has_page and run.cooking.held.is_empty() and not run.cooking.has_mix("main_dish", "popcorn"), "called back")
	# Losing costs the meal, and nothing else.
	main.player._hurt_safe = 0.0
	main.player.vitals.health = 1.0
	main.player.take_hit(Hit.new(100000.0))
	await frames(130)
	check(not run.in_dungeon and run.cooking.taken == page and run.host_wins == 0 and "You wrote this" in main.message.text, "the Host keeps it (%s)" % main.message.text)
	host = await _enter_host()
	host.angry = true
	host.vitals.kill()
	await frames(5)
	check(run.host_wins == 1 and run.cooking.taken.is_empty() and run.cooking.own_pages == ([page] as Array[Dictionary]) and run.boss_level == 0, "won back")
	check("one bite" in main.message.text, "nobody has ever seen them eat")
	await shot("host_beaten")
	var again := RunState.new()
	check(SaveFile.restore(again, SAVE) and again.host_wins == 1 and again.cooking.own_pages.size() == 1, "saved at once")
	main.player.global_position = main.room.global_position
	await frames(3)
	await take_way_out()
	check(not run.in_dungeon and main.room.get_children().any(func(node: Node) -> bool: return node is LongTable), "and the table is set")
	check(run.host_level() == 6 and run.cooking.can_write(), "the next one is harder")
	await shot("kitchen_table")
	main.player.position = at(0, -7.5)
	await frames(3)
	check("face the Critic" in main.prompt.text, "until then the Critic is back")


## Nothing may break, whatever you write. Each recipe is first once and second once.
func _test_every_recipe(only: String) -> void:
	main._on_door_used(Vector2i.RIGHT)
	await frames(30)
	main.room.set_enemies(false)
	main.room.enemies_on = false
	var ids: Array = Data.twists.recipes.keys()
	for i in ids.size():
		if only != "" and i % 4 != int(only):
			continue
		var own := _some_page(ids[i], ids[(i + 7) % ids.size()])
		var host: OwnGuardian = add_enemy(OwnPage.to_kind("host" if i % 2 else "own", own), at(6, 0))
		main.player.global_position = at(-6, 0)
		main.player.vitals.max_health = 100000.0
		main.player.vitals.health = 100000.0
		host.angry = i % 3 == 0
		var seen := {}
		for step in 2400:
			await frames(1)
			if host.state in [Enemy.State.WINDUP, Enemy.State.ROLL]:
				seen[host.recipe] = true
			if step % 40 == 0:
				main.player.global_position = at(-6 + 5 * sin(step * 0.02), 4 * cos(step * 0.03))
			if seen.size() == 3 and host.state == Enemy.State.CHASE:
				break
		check(seen.size() == 3, "%s uses all it has (%s, %s)" % [own.name, own.first, seen.keys()])
		await clear_enemy()
		main._clear_shots()
		main.room.enemies_on = false
		main.run.cooking.hold_page({})


func _clear_room() -> void:
	for i in 600:
		if main.room.enemies.is_empty():
			return
		for enemy: Enemy in main.room.enemies.duplicate():  # all, because a Macaron waits for its other half
			if is_instance_valid(enemy):
				enemy.vitals.kill()
		await frames(1)
	check(false, "the room can be cleared (%s, %s, %s)" % [main.room.enemies.map(func(enemy: Enemy) -> String: return "%s dead %s" % [enemy.get_script().resource_path.get_file(), enemy.vitals.is_dead()]), main.plan.rules.mods, main.here])


func _test_table() -> void:
	var run := main.run
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for number: int in [1, 2, 5, 10, 14]:
		for i in 30:
			var plan: FloorPlan = FloorPlan.long_table(rng, number, page, "garden")
			var kinds := plan.rooms.values().map(func(info: FloorPlan.RoomInfo) -> int: return info.kind)
			check(plan.rooms.size() == 5 and kinds == [FloorPlan.Kind.FIGHT, FloorPlan.Kind.FIGHT, FloorPlan.Kind.FIGHT, FloorPlan.Kind.SAFE, FloorPlan.Kind.PAGE], "fights, a safe room and a page")
			check(plan.rooms.values().all(func(info: FloorPlan.RoomInfo) -> bool: return info.biome != "garden" and info.layout != "" and not info.doors.is_empty()) and plan.rooms_between(FloorPlan.ENTRANCE, plan.rooms.keys().back()) == 4, "in a row, somewhere else")
			check(plan.rules.level == mini(number, 10) and "twin" not in plan.rules.mods and plan.spore.over == maxi(number - 10, 0), "level %d" % number)
	check(Spore.rules({"level": 10, "mods": [], "over": 4}).health > Spore.rules({"level": 10, "mods": []}).health * 1.5, "it goes on getting harder")
	_mend_all()
	run.cooking.taken = {}
	var other := page
	var rng_other := RandomNumberGenerator.new()
	rng_other.seed = 8
	while other.ingredients.any(func(id: String) -> bool: return id in page.ingredients):
		other = OwnPage.sample(rng_other)
	other = OwnPage.make(other.dish, other.ingredients, "mole", "curry")
	check(OwnPage.problem(other, [page]) == "", "another page (%s)" % OwnPage.problem(other, [page]))
	run.cooking.own_pages.assign([page, other])
	run.host_wins = 1
	main.go_to_kitchen("")
	await frames(3)
	_cook(page)
	for node in main.room.get_children():
		if node is LongTable:
			main.player.global_position = node.global_position + Vector2(0, 30)
	await frames(3)
	check("Long Table" in main.prompt.text, "you can sit down")
	await tap(KEY_E)
	await frames(200)
	check(main.plan.course == 1 and run.in_dungeon and main.player.visible and "Course 1" in main.message.text, "the first course (%s)" % main.message.text)
	await shot("table_course")
	main.player._hurt_safe = 100000.0  # this is about the way, not the fights
	for course: int in [1, 2]:
		main.player.vitals.health = 60.0
		for i in 4:
			await _clear_room()
			await frames(4)
			check(main.room.info.cleared, "room %d is cleared" % i)
			main._on_door_used(main.plan.rooms.keys()[i + 1] - main.here)
			await frames(30)
		var guard: OwnGuardian = main.room.enemies[0]
		check(guard.page == run.cooking.own_pages[course - 1] and not guard.is_host, "a page of yours at the end")
		main.big_map.visible = true
		await frames(2)
		await shot("table_map")
		main.big_map.visible = false
		await shot("table_guardian")
		guard.vitals.kill()
		await frames(5)
		check(main.room.is_end_of_course() and run.longest_table == course and run.cooking.pages.is_empty(), "course %d is done" % course)
		check(not main.room.get_children().any(func(node: Node) -> bool: return node.get("recipe") != null), "it leaves no page")
		main.room.leave()
		check(main.room.info.drops.any(func(drop: Dictionary) -> bool: return Data.trait_of(drop.get("item", "")) != ""), "but something with a trait (%s)" % [main.room.info.drops])
		main.room.process_mode = Node.PROCESS_MODE_INHERIT
		main.room._active = true
		main.player.global_position = main.room.global_position
		await frames(3)
		check("on to course %d" % (course + 1) in main.prompt.text, "further down (%s)" % main.prompt.text)
		await shot("table_ring")
		var health: float = main.player.vitals.health
		await tap(KEY_E)
		await frames(200)
		check(main.plan.course == course + 1 and main.here == FloorPlan.ENTRANCE and main.player.is_physics_processing(), "course %d" % (course + 1))
		check(main.player.vitals.health == health and not run.cooking.meal.is_empty() and run.cooking.has_mix("appetizer", "smokehouse"), "you keep your health and your meal (%s, %s, %s)" % [health, main.player.vitals.health, run.cooking.meal_names()])
	for i in 3:
		await _clear_room()
		await frames(4)
		main._on_door_used(main.plan.rooms.keys()[i + 1] - main.here)
		await frames(30)
	run.collect("corn:3", 2)
	main.player.global_position = main.room.global_position
	await frames(3)
	await take_way_out()
	check(not run.in_dungeon and "Long Table after 2 courses" in main.message.text and run.longest_table == 2, "home from a safe room (%s)" % main.message.text)
	var again := RunState.new()
	check(SaveFile.restore(again, SAVE) and again.longest_table == 2, "saved")
	await toggle_station()
	main.station.book_button.pressed.emit()
	await frames(3)
	check("The Long Table: 2 courses" in main.recipe_book._count.text, "and it's on the cover")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
