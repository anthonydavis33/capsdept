extends SceneTree
## Stock, slot, meal and health rules. Must print RULES OK.
## Growing floors takes most of the time, so it can run apart: "-- --part=floors" and "-- --part=rest".

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Recipe := preload("res://scripts/core/recipe.gd")
const Loot := preload("res://scripts/core/loot.gd")
const Stew := preload("res://scripts/core/stew.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const EnemyGroup := preload("res://scripts/core/enemy_group.gd")
const Web := preload("res://scripts/core/web.gd")
const Spore := preload("res://scripts/core/spore.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Pantry := preload("res://tests/pantry.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Vitals := preload("res://scripts/core/vitals.gd")

const TABLE := "pepper:1"
const CHOICE := "pepper:2"
const PRIME := "pepper:3"
const MAIN := "main_dish/spice/0"
const MAIN_2 := "main_dish/spice/1"
const SIDE := "side/spice/0"
const SIDE_2 := "side/spice/1"

var failures := 0


func _init() -> void:
	var part := ""
	for argument in OS.get_cmdline_user_args():
		part = argument.trim_prefix("--part=")
	if part != "rest":
		_test_grown_floors()
	if part != "floors":
		_test_rest()
	print("RULES OK" if failures == 0 else "RULES FAILED: %d" % failures)
	quit(mini(failures, 1))


func _test_rest() -> void:
	_test_data()
	_test_slots()
	_test_nothing_lost()
	_test_meals()
	_test_ingredients()
	_test_reactions()
	_test_discovery()
	_test_combos()
	_test_potions()
	_test_loot()
	_test_floor()
	_test_refill()
	_test_stew()
	_test_enemy_groups()
	_test_bag()
	_test_theft()
	_test_save()
	_test_weapons()
	_test_vitals()
	_test_elements()
	_test_rolls()
	_test_twists()
	_test_recipes()
	_test_spores()
	_test_spore_loot()
	_test_rare()
	_test_web()
	_test_traits()
	_test_trait_loot()
	_test_refining()
	_test_benches()


func check(passed: bool, what: String) -> void:
	if not passed:
		failures += 1
		printerr("FAIL: ", what)


func kitchen(amount: int = 2) -> Cooking:
	var cooking := Cooking.new()
	for item: String in [TABLE, CHOICE, PRIME]:
		cooking.add(item, amount)
	return cooking


func total(cooking: Cooking, item: String) -> int:
	return cooking.count(item) + cooking.slotted.values().count(item)


func _test_data() -> void:
	check(Data.slots.size() == 25, "25 sub-slots")
	check(Data.item_name(TABLE) == "Table Pepper", "table name")
	check(Data.item_name(CHOICE) == "Pepper", "choice has no prefix")
	check(Data.item_name(PRIME) == "Prime Pepper", "prime name")
	for slot in Data.slots:
		var allowed := Data.type_of(slot) in ["spice", "garnish", "flavor"]
		check(Data.fits(CHOICE, slot) == allowed, "pepper fit in " + slot)


func _test_slots() -> void:
	var c := kitchen()
	check(c.place(CHOICE, MAIN) and c.count(CHOICE) == 1, "placing takes one")
	check(c.count(TABLE) == 2 and c.count(PRIME) == 2, "qualities stack separately")
	check(not c.place(CHOICE, "main_dish/protein/0") and c.count(CHOICE) == 1, "wrong slot refused")
	check(not c.place(CHOICE, "main_dish/spice/4") and c.count(CHOICE) == 1, "unknown slot refused")
	check(not c.move(MAIN, "side/base/0") and c.slotted[MAIN] == CHOICE, "wrong move refused, item stays")
	check(not c.move(MAIN, MAIN) and c.slotted[MAIN] == CHOICE, "move onto itself changes nothing")
	check(c.move(MAIN, SIDE) and not c.slotted.has(MAIN) and c.slotted[SIDE] == CHOICE, "move")
	check(not c.move(MAIN, SIDE_2), "nothing to move")
	check(c.place(PRIME, SIDE) and c.count(CHOICE) == 2 and c.count(PRIME) == 1, "replacing returns the old one")
	c.place(TABLE, MAIN)
	check(c.move(MAIN, SIDE) and c.slotted[MAIN] == PRIME and c.slotted[SIDE] == TABLE, "swap")
	check(c.take_out(SIDE) and c.count(TABLE) == 2, "taking out returns it")
	check(not c.take_out(SIDE) and c.count(TABLE) == 2, "taking out twice gives nothing")
	c.add(CHOICE, -1)
	c.add("nonsense:2")
	check(c.count(CHOICE) == 2 and c.count("nonsense:2") == 0, "bad stock refused")
	var one := Cooking.new()
	one.add(CHOICE)
	check(one.place(CHOICE, MAIN) and not one.place(CHOICE, MAIN_2), "can't slot what you don't have")


## Thousands of random actions, legal and not: totals must never change except by eating.
func _test_nothing_lost() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var c := kitchen(4)
	var items: Array[String] = [TABLE, CHOICE, PRIME]
	var expected: Array[int] = [4, 4, 4]
	for step in 20000:
		var slot := Data.slots[rng.randi() % Data.slots.size()]
		var other := Data.slots[rng.randi() % Data.slots.size()]
		match rng.randi() % 100:
			0:
				for i in 3:
					expected[i] -= c.slotted.values().count(items[i])
				c.eat()
				for i in 3:
					c.add(items[i], 4 - expected[i])
				expected = [4, 4, 4]
			var roll when roll < 40: c.place(items[rng.randi() % 3], slot)
			var roll when roll < 80: c.move(slot, other)
			_: c.take_out(slot)
		for i in 3:
			if total(c, items[i]) != expected[i]:
				check(false, "step %d changed the number of %s" % [step, items[i]])
				return
		for filled in c.slotted:
			if not Data.fits(c.slotted[filled], filled):
				check(false, "step %d broke a slot restriction" % step)
				return


## Eats a meal made of {slot: item}, adding what it needs first.
func eat(c: Cooking, contents: Dictionary) -> void:
	for slot: String in contents:
		c.add(contents[slot])
		check(c.place(contents[slot], slot), "%s should fit %s" % [contents[slot], slot])
	c.eat()


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _test_meals() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	check(c.stock.size() == 10 and c.count(CHOICE) == 4, "starts with the whole pantry")
	check(not c.eat(), "can't eat nothing")
	c.add(PRIME)
	c.place(PRIME, SIDE)
	check(run.stat("move_speed") == 600.0, "no effect before eating")
	c.eat()
	check(run.stat("move_speed") == 720.0 and c.slotted.is_empty(), "prime side")
	check(c.count(PRIME) == 0, "eating uses it up")
	check(not c.eat() and run.stat("move_speed") == 720.0, "empty meal keeps the old one")
	eat(c, {SIDE: TABLE})
	check(run.stat("move_speed") == 660.0, "table side replaces, not stacks")
	eat(c, {SIDE: CHOICE, SIDE_2: PRIME})
	check(run.stat("move_speed") == 810.0, "two in one meal add up")
	check(c.effects("main_dish").is_empty(), "side gives no fire")
	eat(c, {MAIN: CHOICE, MAIN_2: TABLE})
	check(c.effects("main_dish") == (["fire"] as Array[String]), "main gives fire once")
	check(c.effects("appetizer").is_empty(), "main dish fire stays on the primary attack")
	check(run.stat("move_speed") == 600.0 and run.stat("attack_damage") == 10.0, "old speed is gone")
	c.place(CHOICE, MAIN)
	c.place(CHOICE, MAIN_2)
	check(c.slot_hint(MAIN) == "Primary attacks burn" and c.slot_hint(MAIN_2) == "Adds nothing", "slot hints")


func _test_ingredients() -> void:
	check(Data.ingredients.size() == 42 and Data.pantry().size() == 10 and Data.rare().size() == 6 and Data.rare(7).size() == 4 and Data.rare(4).is_empty(), "ten ingredients, twenty-six only from enemies and six rare ones, two of those from level 8")
	for id: String in Data.ingredients:
		var ingredient := Data.ingredient_of(id + ":2")
		for dish: Dictionary in Data.dishes:
			check(Data.slots.any(func(slot: String) -> bool: return Data.dish_of(slot) == dish.id and Data.fits(id + ":2", slot)),
					"%s fits somewhere in %s" % [id, dish.id])
			for stat: String in ingredient.effects.get(dish.id, {}).get("stats", {}):
				check(Data.balance.player.stats.has(stat) and Data.balance.stat_text.has(stat), "%s uses stat %s" % [id, stat])
			for grant: String in ingredient.effects.get(dish.id, {}).get("grants", []):
				check(Data.balance.effects.has(grant), "%s grants %s" % [id, grant])
	var run := Pantry.fill(RunState.new())
	eat(run.cooking, {"main_dish/extra/0": "butter:2", MAIN: "salt:2"})
	check(near(run.stat("attack_damage"), 14.6), "salt adds 15% to the dish")
	eat(run.cooking, {"main_dish/extra/0": "butter:2", SIDE: "salt:2"})
	check(near(run.stat("attack_damage"), 14.0), "salt only works in its own dish")


func _fires(id: String, dish: String, ids: Array) -> bool:
	var items: Array[String] = []
	for ingredient: String in ids:
		items.append(ingredient + ":2")
	return Recipe.reacts(id, dish, items)


func _test_reactions() -> void:
	check(_fires("aromatic_burst", "main_dish", ["garlic", "garlic"]), "two garlics react")
	check(not _fires("aromatic_burst", "main_dish", ["garlic"]), "one garlic doesn't")
	check(not _fires("aromatic_burst", "main_dish", ["garlic", "pepper"]), "a bystander doesn't count")
	check(_fires("curdled", "main_dish", ["egg", "vinegar"]), "curdled with acid but no citrus")
	check(not _fires("curdled", "main_dish", ["egg", "vinegar", "chili"]), "heat blocks curdled")
	check(_fires("maillard", "main_dish", ["egg", "chili"]), "maillard")
	check(not _fires("maillard", "main_dish", ["egg", "chili", "lemon"]), "acid blocks maillard")
	check(not _fires("maillard", "side", ["egg", "chili"]), "maillard only works in attack dishes")
	check(_fires("smoke_and_char", "main_dish", ["egg", "chili", "butter"]), "smoke and char")
	check(not _fires("smoke_and_char", "main_dish", ["egg", "chili"]), "smoke and char needs fat")
	for id: String in Data.reactions:
		var where := _find_recipe(id)
		check(where != "", "%s can be cooked" % id)
		print("  %s: %s" % [id, where])
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	eat(c, {"main_dish/protein/0": "egg:2", "appetizer/spice/0": "chili:2"})
	check(c.known_reactions.is_empty(), "dishes don't react with each other")
	eat(c, {"main_dish/protein/0": "egg:2", MAIN: "chili:2"})
	check(near(run.stat("attack_damage"), 24.0), "maillard damage")
	eat(c, {"appetizer/protein/0": "egg:2", "appetizer/spice/0": "chili:2"})
	check(near(run.stat("secondary_damage"), 23.0) and near(run.stat("attack_damage"), 10.0), "appetizer maillard is for the secondary")
	eat(c, {"main_dish/extra/0": "butter:2", "main_dish/topping/0": "lemon:2"})
	check(near(run.stat("attack_damage"), 12.8) and near(c.lasting("main_dish"), 1.25), "curdled and emulsified together")
	eat(c, {SIDE: "garlic:2", SIDE_2: "garlic:2"})
	check(near(run.stat("move_speed"), 990.0), "side aromatic burst")


## Searches legal slots for a pair, then a trio, that triggers a reaction.
func _find_recipe(id: String) -> String:
	for size: int in [2, 3]:
		for dish: Dictionary in Data.dishes:
			var slots := Data.slots.filter(func(slot: String) -> bool: return Data.dish_of(slot) == dish.id)
			var found := _search(id, dish.id, slots, 0, [], size)
			if found != "":
				return found
	return ""


func _search(id: String, dish: String, slots: Array, at: int, used: Array, size: int) -> String:
	if used.size() == size:
		return "%s in %s" % [" + ".join(used), dish] if _fires(id, dish, used) else ""
	for i in range(at, slots.size()):
		for ingredient: String in Data.ingredients:
			if Data.fits(ingredient + ":2", slots[i]):
				var found := _search(id, dish, slots, i + 1, used + [ingredient], size)
				if found != "":
					return found
	return ""


func _test_discovery() -> void:
	var c := Pantry.fill(RunState.new()).cooking
	c.place("egg:2", "main_dish/protein/0")
	c.place("chili:2", MAIN)
	check(c.slot_hint(MAIN) == "???", "unknown until eaten")
	check(c.preview_lines() == (["Main Dish: ???"] as Array[String]), "preview hides it too")
	c.eat()
	check(c.new_reactions == (["maillard"] as Array[String]), "reaction announced")
	c.place("chili:2", MAIN)
	check(c.slot_hint(MAIN) == "Primary attacks burn, +3 damage", "known after eating")
	c.place("chili:2", "appetizer/spice/0")
	check(c.slot_hint("appetizer/spice/0") == "???", "still unknown in another dish")
	c.take_out("appetizer/spice/0")
	c.place("egg:2", "main_dish/protein/0")
	check("Maillard!" in c.preview_lines()[0], "known reaction shows in the preview")
	c.eat()
	check(c.new_reactions.is_empty(), "only announced once")
	eat(c, {"main_dish/topping/0": "honey:2"})
	c.place("honey:2", "main_dish/topping/0")
	c.place("chili:2", MAIN)
	check(not "???" in c.preview_lines()[0] and not "Caramelized" in c.preview_lines()[0], "undiscovered reaction isn't leaked")


func _test_combos() -> void:
	var c := Cooking.new()
	eat(c, {"main_dish/protein/0": "egg:2", MAIN: CHOICE})
	eat(c, {MAIN: "chili:2"})
	check(c.combos().is_empty(), "nothing listed before a reaction is found, even when both parts are known")
	eat(c, {"main_dish/protein/0": "egg:2", MAIN: "chili:2"})
	var known := c.combos().filter(func(combo: Dictionary) -> bool: return combo.reaction == "maillard")
	check(known.size() == 1 and known[0].dish == "main_dish" and known[0].ingredients == ["chili", "egg"], "then only in the dish it's known for (%s)" % [known])
	var combo: Dictionary = known[0]
	check(c.missing_for(combo) == (["chili", "egg"] as Array[String]) and not c.place_combo(combo) and c.slotted.is_empty(), "needs the ingredients")
	c.add("egg:1")
	c.add("egg:3")
	c.add("chili:2", 2)
	c.add("salt:2")
	c.add("vinegar:2")
	c.add("mushroom:2")
	c.place("salt:2", MAIN)
	c.place("vinegar:2", "main_dish/topping/0")
	c.place("mushroom:2", "main_dish/protein/0")
	check(c.place_combo(combo), "placed in one go")
	check(c.slotted.get("main_dish/protein/0") == "egg:3" and "chili:2" in c.slotted.values(), "best quality first")
	check(c.slotted.get(MAIN) == "salt:2", "what isn't in the way stays")
	check(c.count("vinegar:2") == 1 and c.count("mushroom:2") == 1 and c.slotted.size() == 3, "what blocks it or is in the way goes back to stock")
	check(c.count("chili:2") == 1 and c.count("egg:1") == 1, "takes one of each")
	check(c.is_placed(combo) and c.place_combo(combo) and c.slotted.size() == 3 and c.count("chili:2") == 1, "placing it again changes nothing")
	# A part that is in stock nowhere but already in the dish.
	c = Cooking.new()
	eat(c, {"main_dish/protein/0": "egg:2", MAIN: "chili:2"})
	c.add("egg:2")
	c.add("chili:1")
	c.place("chili:1", MAIN_2)
	check(c.missing_for(combo).is_empty() and c.place_combo(combo) and c.slotted.size() == 2 and c.slotted.get(MAIN_2) == "chili:1", "uses what's already there")


func _test_potions() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	check(run.potions == 0 and not run.use_potion(), "no potion without a drink")
	eat(c, {"drink/liquid/0": "lemon:2"})
	check(run.potions == 1, "any drink gives one")
	eat(c, {"drink/liquid/0": "lemon:2", "drink/flavor/0": "chili:2", "drink/enhancement/0": "salt:2"})
	check(run.potions == 2, "salt adds one")
	check(run.attack_effects("main_dish").is_empty(), "no effect before drinking")
	check(run.use_potion() and run.potions == 1, "using one")
	check(run.attack_effects("main_dish") == (["fire", "poison"] as Array[String]), "potion works on both attacks")
	check(run.attack_effects("appetizer").size() == 2, "potion works on both attacks")
	run.tick(8.1)
	check(run.attack_effects("main_dish").is_empty(), "potion wears off")
	run.use_potion()
	check(not run.use_potion(), "runs out")
	eat(c, {SIDE: CHOICE})
	check(run.potions == 0 and run.potion_left == 0.0, "a meal without a drink has no potions")


func _test_loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var seen := {}
	for i in 1000:
		var items := Loot.roll(rng, 3, "crab")
		check(items.size() in [1, 2], "1 or 2 drops")
		check(items[0].begins_with("crab:") and items.slice(1).all(func(item: String) -> bool: return not item.begins_with("crab:")), "its own first, then from the pantry")
		for item in items:
			check(Data.is_item(item), "drop exists: " + item)
			seen[item] = true
	check(seen.size() == 33, "everything in the pantry can drop in every quality")
	var last := Loot.quality_weights(1)
	check(last == PackedFloat32Array([65, 30, 5]), "shallow odds")
	for depth in range(2, 6):
		var odds := Loot.quality_weights(depth)
		check(odds[0] < last[0] and odds[2] > last[2], "better quality at depth %d" % depth)
		last = odds
	var plain := 0
	var plain_prime := 0
	var elite := 0
	var elite_prime := 0
	for i in 2000:
		for item in Loot.roll(rng, 1, "corn"):
			plain += 1
			plain_prime += int(Data.quality_of(item) == 3)
		for item in Loot.roll(rng, 1, "corn", true):
			elite += 1
			elite_prime += int(Data.quality_of(item) == 3)
	check(elite > plain * 1.5 and elite_prime > plain_prime * 4, "elites drop more and better")
	var from_enemies := {}
	for kind in EnemyGroup.kinds() + EnemyGroup.minibosses():
		from_enemies[Data.balance.enemies[kind].ingredient] = true
		check(Data.ingredients.has(Data.balance.enemies[kind].ingredient), kind + " drops something real")
	for id: String in Data.ingredients:
		check(id in Data.pantry() or from_enemies.has(id) or id in Data.rare(), "%s can be found" % id)
		check(ResourceLoader.exists("res://art/ingredients/%s.png" % id), id + " has a picture")
	for biome: String in Data.biomes:
		for i in 100:
			var items := Loot.roll(rng, 3, "crab", true, biome)
			check(items.slice(1).all(func(item: String) -> bool: return item.get_slice(":", 0) in Data.biomes[biome].pantry), "only from the pantry of the " + biome)
	for id in Data.pantry():
		check(Data.biomes.values().any(func(biome: Dictionary) -> bool: return id in biome.pantry), id + " drops in some biome")
	check(Loot.quality_weights(9) == PackedFloat32Array([15, 45, 40]), "deep odds")


func _test_floor() -> void:
	var rng := RandomNumberGenerator.new()
	var shapes := {}
	var first := {}
	for i in 150:
		rng.seed = i
		var plan: FloorPlan = FloorPlan.with_dungeon(rng)
		shapes[str(plan.rooms.keys())] = true
		first[plan.rooms[FloorPlan.ENTRANCE].biome] = true
		check(plan.dungeon_cells().size() == 18 and plan.rooms.size() == 20, "eighteen rooms, the kitchen and practice")
		check(plan.rooms[FloorPlan.HOME].doors.size() == 2 and not plan.rooms.has(FloorPlan.BOSS_CELL), "the kitchen only leads to practice and the dungeon")
		var safe: Array[Vector2i] = []
		for cell in plan.rooms:
			var room := plan.rooms[cell]
			for side in FloorPlan.SIDES:
				check(plan.rooms.has(cell + side) == (side in room.doors), "doors match neighbours")
			check(room.cleared == (room.kind not in [FloorPlan.Kind.FIGHT, FloorPlan.Kind.MINIBOSS]) and room.layout != "", "only fights have enemies")
			if room.kind == FloorPlan.Kind.SAFE:
				safe.append(cell)
				check(room.depth >= 3 and room.doors.size() == 1 and room.stew != null, "safe rooms are dead ends away from the kitchen")
		check(plan.biomes.size() == 3 and plan.dungeon_cells().all(func(cell: Vector2i) -> bool: return plan.rooms[cell].biome in plan.biomes), "three biomes")
		for biome in plan.biomes:
			var cells := plan.biome_cells(biome)
			check(cells.size() >= 4, "every biome has at least four rooms")
			var together: Array[Vector2i] = [cells[0]]
			for cell in together:
				for side in plan.rooms[cell].doors:
					if cell + side in cells and cell + side not in together:
						together.append(cell + side)
			check(together.size() == cells.size(), "and is one cluster")
			var kinds := cells.map(func(cell: Vector2i) -> FloorPlan.Kind: return plan.rooms[cell].kind)
			check(kinds.count(FloorPlan.Kind.SAFE) == 1 and kinds.count(FloorPlan.Kind.MINIBOSS) == 1, "with one safe room and one miniboss")
			var lair: Vector2i = cells[kinds.find(FloorPlan.Kind.MINIBOSS)]
			check(plan.rooms[lair].doors.size() == 1 and plan.rooms[lair].depth >= 3, "minibosses are at a dead end")
		for a in safe:
			for b in safe:
				check(a == b or plan.rooms_between(a, b) >= 4, "at least 4 rooms apart")
		var elites := plan.dungeon_cells().filter(func(cell: Vector2i) -> bool: return plan.rooms[cell].elite)
		check(elites.size() == 2, "two elite rooms")
		var guarded := safe.filter(func(cell: Vector2i) -> bool: return plan.rooms[plan.way_to(cell)[-2]].elite)
		check(guarded.size() == 1 and safe.all(func(cell: Vector2i) -> bool: return plan.rooms[cell].depth >= plan.rooms[guarded[0]].depth), "an elite room guards the nearest one")
		for cell in safe:
			check(cell in guarded or plan.way_to(cell).all(func(on_way: Vector2i) -> bool: return not plan.rooms[on_way].is_dangerous()), "the others have no elites on the way")
			check(plan.rooms_between(FloorPlan.HOME, cell) == plan.rooms[cell].depth, "distance follows the doors")
		var reached: Array[Vector2i] = [FloorPlan.HOME]
		for cell in reached:
			for side in plan.rooms[cell].doors:
				if cell + side not in reached:
					reached.append(cell + side)
		check(reached.size() == 20, "every room can be reached")
	check(shapes.size() > 140 and first.size() == Data.biomes.size(), "floors differ (%d of 150), and can start in any biome" % shapes.size())


func _test_refill() -> void:
	var rng := RandomNumberGenerator.new()
	var plan: FloorPlan = FloorPlan.with_dungeon(rng)
	var way: Array[Vector2i] = plan.way_to(plan.dungeon_cells().reduce(func(a: Vector2i, b: Vector2i) -> Vector2i: return a if plan.rooms[a].depth > plan.rooms[b].depth else b))
	for cell in way:
		plan.rooms[cell].visited = true
		plan.rooms[cell].cleared = true
	for i in 20:
		var filled := plan.refill(rng, way[-1], way[-2])
		check(filled.size() == mini(2 if plan.rooms[way[-1]].depth >= 4 else 1, filled.size()), "at most two")
		check(i > 0 or filled.size() >= 1, "at least one at first")
		for cell in filled:
			var room := plan.rooms[cell]
			check(cell in way and cell not in [way[-1], way[-2], FloorPlan.HOME] and room.refilled and not room.cleared and room.kind == FloorPlan.Kind.FIGHT, "fills one you cleared")
	var some := 0
	for i in 1000:
		var items := Loot.roll_refilled(rng, 3, "crab", false)
		check(items.is_empty() or (items.size() == 1 and items[0].begins_with("crab:")), "at most its own ingredient")
		some += items.size()
	check(absi(some - 400) < 60, "less than half drop anything (%d of 1000)" % some)


func _test_stew() -> void:
	var run := Pantry.fill(RunState.new())
	run.cooking.add("honey:2")
	run.cooking.place("honey:2", "main_dish/topping/0")
	run.cooking.eat()
	run.start()
	for item: String in ["clam:1", "clam:3", "corn:2", "salt:1"]:
		run.collect(item, 1)
	var stew := Stew.new()
	check(not stew.add(run, "egg:1"), "only from the bag")
	check(stew.add(run, "clam:1") and stew.add(run, "corn:2") and stew.add(run, "salt:1") and not stew.add(run, "clam:3"), "three fit")
	stew.take_out(run, 2)
	check(run.bag == ({"clam:3": 1, "salt:1": 1} as Dictionary[String, int]), "taking out gives it back (%s)" % run.bag)
	check(stew.healing() == 8.0 + 4.0 + 8.0 + 8.0, "heals by quality (%s)" % stew.healing())
	check(stew.eat(run) == 28.0 and stew.parts.is_empty() and run.cooking.extras.is_empty(), "right away it only heals")
	run.collect("clam:1", 1)
	stew.add(run, "clam:1")
	stew.add(run, "clam:3")
	check(Stew.ready_item(stew.parts[1]) == "", "not ready yet")
	stew.simmer()
	check(Stew.ready_item(stew.parts[0]) == "clam:1" and Stew.ready_item(stew.parts[1]) == "clam:2", "better ones have a head start")
	for i in 4:
		stew.simmer()
	check(Stew.ready_item(stew.parts[0]) == "clam:3", "five rooms make anything Prime")
	stew.take_out(run, 1)
	var potions := run.potions
	run.potions = 0
	stew.eat(run)
	check(run.twist("main_dish", "ricochet") == 3.0 and run.potions == 0 and potions == 0, "it joins the main dish")
	check(run.cooking.has_mix("main_dish", "sticky_shell") and "sticky_shell" in run.cooking.new_mixes and "Sticky Shell" in run.cooking.news()[0], "and mixes with what's there")
	check(run.cooking.known.has("clam/main_dish") and "+Clam" in run.cooking.meal_names()[0], "you learn from it (%s)" % [run.cooking.meal_names()])
	run.extract()
	check(run.cooking.extras.is_empty() and run.twist("main_dish", "ricochet") == 0.0, "until the run ends")
	# Without any meal it works too.
	run.start()
	run.collect("clam:1", 1)
	stew.add(run, "clam:1")
	stew.simmer()
	stew.eat(run)
	check(run.twist("main_dish", "ricochet") == 1.0, "no meal needed")


func _test_enemy_groups() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for i in 600:
		var depth := 1 + i % 6
		var amount := 2 + i % 5
		var group := EnemyGroup.pick(rng, amount, depth)
		check(group.size() == amount, "a full group")
		var counts := {}
		for kind in group:
			counts[kind] = counts.get(kind, 0) + 1
			seen[kind] = true
			check(depth >= Data.balance.enemies[kind].from_depth, "%s not this early" % kind)
		check(counts.size() <= 3, "at most three kinds")
		for kind: String in counts:
			check(counts[kind] <= Data.balance.enemies[kind].get("most", amount), "not too many of " + kind)
	for biome: String in Data.biomes:
		for i in 100:
			check(EnemyGroup.pick(rng, 11, 1 + i % 9, biome).size() == 11, "the biggest groups fit in the " + biome)
	for biome: String in Data.biomes:
		var found := {}
		for i in 300:
			for kind in EnemyGroup.pick(rng, 2 + i % 5, 1 + i % 8 if i % 8 > 0 else 4, biome):
				found[kind] = true
		check(found.size() == Data.biomes[biome].enemies.size() and Data.biomes[biome].enemies.all(func(kind: String) -> bool: return found.has(kind)), "only the enemies of the %s (%s)" % [biome, found.keys()])
	for kind in EnemyGroup.kinds():
		check(Data.biomes.values().any(func(biome: Dictionary) -> bool: return kind in biome.enemies), kind + " lives in some biome")
	check(seen.size() == EnemyGroup.kinds().size() and not seen.has("pea"), "every kind turns up, and peas only from a pod")
	check(not seen.has("dough_half") and not seen.has("dough_quarter"), "and small dough only from a big one")


func _test_theft() -> void:
	var rng := RandomNumberGenerator.new()
	var run := Pantry.fill(RunState.new())
	check(run.lose_one(rng) == "", "nothing to steal")
	run.start()
	run.collect("egg:2", 2)
	run.collect("salt:3", 1)
	var stock := run.cooking.stock.duplicate()
	var taken: Array[String] = [run.lose_one(rng), run.lose_one(rng), run.lose_one(rng)]
	taken.sort()
	check(taken == (["egg:2", "egg:2", "salt:3"] as Array[String]) and run.bag.is_empty(), "takes one at a time from the bag (%s)" % [taken])
	check(run.cooking.stock == stock, "never from stock")


func _test_bag() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	eat(c, {SIDE: PRIME})
	var stock := c.stock.duplicate()
	run.start()
	run.collect(PRIME, 2)
	run.collect("egg:1", 3)
	check(c.stock == stock and run.bag_size() == 5, "finds go in the bag, not in stock")
	check(run.stat("move_speed") == 720.0, "the meal lasts for the run")
	check(run.extract() == 5 and c.count(PRIME) == 2 and c.count("egg:1") == 3, "extracting keeps everything")
	check(run.bag_size() == 0 and run.stat("move_speed") == 600.0 and not run.in_dungeon, "the run is over")
	for size in 12:
		run = Pantry.fill(RunState.new())
		run.start()
		for i in size:
			run.collect(["egg:1", PRIME, "salt:1"][i % 3], 1)
		var found := run.bag.duplicate()
		var kept := run.die(rng)
		check(kept == ceili(size / 2.0), "dying with %d keeps half, rounded up" % size)
		var back := 0
		for item in ["egg:1", PRIME, "salt:1"]:
			check(run.cooking.count(item) <= found.get(item, 0), "nothing extra comes back")
			back += run.cooking.count(item)
		check(back == kept, "what was kept is in stock")
		check(run.cooking.count(CHOICE) == 4, "stock is safe")


func _test_weapons() -> void:
	for biome: String in Data.biomes:
		var place: Dictionary = Data.biomes[biome]
		for kind: String in ["closed", "through", "glow"]:
			check(ResourceLoader.exists("res://art/gates/%s_%s.png" % [biome, kind]), "%s has a gate that is %s" % [biome, kind])
		check(place.has("looks") or place.has("maps"), biome + " is drawn from tiles or grown")
		var props: Array = place.get("obstacles", []) + place.get("big", []) + place.get("bits", [])
		for look: Dictionary in place.get("looks", []):
			check(Data.tiles.has(look.walls), look.walls + " says which tile goes where")
			props += look.decor
			for tiles: String in [look.walls] + look.patches:
				check(ResourceLoader.exists("res://art/tiles/%s.png" % tiles), tiles + " has a picture")
		for prop: String in props:
			check(ResourceLoader.exists("res://art/props/%s.png" % prop), prop + " has a picture")
	for dish: Dictionary in Data.dishes:
		check(ResourceLoader.exists("res://art/ui/%s.png" % dish.id), dish.id + " has a picture")
	for chef: String in Data.chefs:
		check(ResourceLoader.exists("res://art/portraits/%s.png" % chef), chef + " has a portrait")
		check(Data.weapons[Data.chefs[chef].primary].slot == "primary" and Data.chef_art(chef) != null, chef + " has a primary and art")
	var needs := {"shot": ["speed", "range"], "leap": ["distance", "seconds", "radius", "push", "hold", "least"], "swing": ["forward", "radius", "push"], "charge": ["distance", "seconds", "radius", "push"],
			"boomerang": ["speed", "range"], "bomb": ["range", "seconds", "radius", "push"]}
	for id: String in Data.weapons:
		check(Data.weapon_art(id) != null and Data.weapons[id].has_all(needs[Data.weapons[id].kind] + ["name", "about", "damage", "interval", "push", "weight", "sound"]), id + " is complete")
	var run := Pantry.fill(RunState.new())
	check(run.weapon_id("main_dish") == "ladle" and run.weapon_id("appetizer") == "big_ladle", "starts as Button")
	eat(run.cooking, {MAIN: "chili:2", "appetizer/protein/0": "mushroom:2"})
	var primary := run.stat("attack_damage")
	run.choose_chef("portobello")
	check(run.weapon_damage("main_dish") == primary * 2.5 and primary > 10.0, "Main Dish boosts whatever primary you have")
	check(not run.choose_secondary("pot_lid") and run.secondary == "big_ladle", "can't choose what you don't own")
	run.start()
	run.hold("pot_lid")
	check(near(run.weapon_damage("appetizer"), run.stat("secondary_damage") * 0.8), "Appetizer boosts a found secondary")
	run.die(RandomNumberGenerator.new())
	check(run.secondary == "big_ladle" and "pot_lid" not in run.unlocked, "dying loses it")
	run.start()
	run.hold("pot_lid")
	run.hold("pepper_bomb")
	run.extract()
	check(run.unlocked == (["big_ladle", "rolling_pin", "pepper_bomb"] as Array[String]) and run.home_secondary == "pepper_bomb", "getting out unlocks the one in hand")
	var path := "user://test_rules_loadout.json"
	SaveFile.store(run, path, true)
	var again := Pantry.fill(RunState.new())
	SaveFile.restore(again, path)
	check(again.chef == "portobello" and again.secondary == "pepper_bomb" and again.unlocked == run.unlocked, "chef and weapons are saved")
	again.restore_loadout("nobody", "ladle", ["gone", "ladle"])
	check(again.chef == "portobello" and again.secondary == "pepper_bomb" and again.unlocked.size() == 3, "skips weapons that don't exist")
	DirAccess.remove_absolute(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var found := {false: 0, true: 0}
	var which := {}
	for elite: bool in found:
		for i in 5000:
			var id := Loot.roll_weapon(rng, elite, "big_ladle", ["big_ladle", "rolling_pin"])
			if id != "":
				found[elite] += 1
				which[id] = which.get(id, 0) + 1
	check(absi(found[false] - 200) < 60 and absi(found[true] - 750) < 110, "weapon odds %s" % found)
	check(not which.has("big_ladle") and which.size() == 3 and which.pot_lid > which.rolling_pin * 2, "favours new ones")


func _test_save() -> void:
	var path := "user://test_rules_save.json"
	DirAccess.remove_absolute(path)
	var saved := Pantry.fill(RunState.new())
	var c := saved.cooking
	check(not SaveFile.restore(saved, path), "no save yet")
	eat(c, {"main_dish/protein/0": "egg:2", MAIN: "chili:3"})
	c.place(CHOICE, SIDE)
	check(SaveFile.store(saved, path, true), "saves")
	var run := Pantry.fill(RunState.new())
	check(SaveFile.restore(run, path), "loads")
	check(run.cooking.count(CHOICE) == 4 and run.cooking.count("egg:2") == 4, "stock, with slotted items back in it")
	check(run.stat("attack_damage") == 26.0 and "maillard" in run.cooking.known_reactions, "meal and discoveries (%s)" % run.stat("attack_damage"))
	run.cooking.place("egg:2", "main_dish/protein/0")
	check(run.cooking.slot_hint("main_dish/protein/0") != "???", "still known")
	SaveFile.store(saved, path, false)
	SaveFile.restore(run, path)
	check(run.cooking.meal.is_empty(), "the meal is gone once a run has started")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version": 1, "stock": {"egg:2": 2, "gone:2": 5, "egg:9": 1}, "meal": {"side/base/0": "pepper:2"}}')
	file.close()
	check(SaveFile.restore(run, path) and run.cooking.stock.size() == 1 and run.cooking.meal.is_empty(), "skips what doesn't exist")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("half a fi")
	file.close()
	run = Pantry.fill(RunState.new())
	check(not SaveFile.restore(run, path) and run.cooking.count(CHOICE) == 4, "a broken save starts fresh")
	check(FileAccess.file_exists(path + ".broken"), "and is kept")
	DirAccess.remove_absolute(path + ".broken")


func _test_twists() -> void:
	var forms := {}
	var flavors := {}
	for id: String in Data.ingredients:
		for dish: Dictionary in Data.dishes:
			var form: String = Data.ingredients[id].effects.get(dish.id, {}).get("form", "")
			if form != "":
				forms[form] = true
				check(Data.twists.forms[form].ingredient == id, "%s is the form of %s" % [form, id])
			if Data.flavor_of(id, dish.id) != "":
				flavors[Data.flavor_of(id, dish.id)] = true
				check(Data.twist(Data.flavor_of(id, dish.id)).ingredient == id, "flavor of " + id)
	check(forms.size() == Data.twists.forms.size() and flavors.size() == Data.twists.flavors.size(), "every form and flavor can be cooked")
	# Every mix has to fit in its dishes, and be known after eating it.
	check(Data.all_mixes().size() == 14 * 25 + 36, "386 mixes (%d)" % Data.all_mixes().size())
	for mix in Data.all_mixes():
		for dish: String in Data.mix_dishes(mix):
			var c := Pantry.fill(RunState.new()).cooking
			var combo := {"mix": mix, "dish": dish, "ingredients": Data.mix_ingredients(mix)}
			for id: String in combo.ingredients:
				c.add(id + ":1")
			var needed := Data.mix_trait(mix)
			if not needed.is_empty():
				check(not c.place_combo(combo) and c.missing_for(combo).size() == 1, "%s needs its trait" % mix)
				c.add(Data.make_item("honey" if needed.on == "" else str(needed.on), 3, needed.id))
			check(c.place_combo(combo), "%s can be put in %s" % [mix, dish])
			if needed.get("on", "none") == "":  # which one it is, is up to you
				check(not c.is_placed(combo) and c.place(Data.make_item("honey", 3, needed.id), "dessert/sweetener/0"), "a leftover of your choice")
			check(c.is_placed(combo), "%s fits in %s" % [mix, dish])
			c.eat()
			check(c.has_mix(dish, mix) and mix in c.new_mixes, "%s in %s" % [mix, dish])
			check(c.mix_combos().any(func(known: Dictionary) -> bool: return known.mix == mix and known.dish == dish), "%s is listed" % mix)
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	for item: String in ["clam:1", "clam:3", "honey:2", "honey:1", "salt:1"]:
		c.add(item, 2)
	check(run.twist("main_dish", "ricochet") == 0.0, "nothing without a meal")
	c.place("clam:3", "main_dish/protein/0")
	check(c.slot_hint("main_dish/protein/0") == "???", "a mystery until eaten")
	c.eat()
	check(run.twist("main_dish", "ricochet") == 3.0 and run.twist("appetizer", "ricochet") == 0.0, "quality makes it go further, in its own dish")
	check("Primary attacks ricochet 3x" in c.meal_lines()[0], "and it's in the text (%s)" % [c.meal_lines()])
	c.place("honey:2", "main_dish/topping/0")
	c.eat()
	check(c.new_mixes.is_empty() and not "sticks" in c.meal_lines()[0], "a flavor needs a form")
	c.place("clam:1", "main_dish/protein/0")
	check(c.mix_hints("honey:2", "main_dish/topping/0") == (["new with Clam: each bounce sticks enemies for 1.0 s and flies to the next"] as Array[String]), "says there's something to find (%s)" % [c.mix_hints("honey:2", "main_dish/topping/0")])
	c.place("honey:2", "main_dish/topping/0")
	check("each bounce ???" in c.preview_lines()[0] and not "Sticky" in c.preview_lines()[0], "but not what (%s)" % [c.preview_lines()])
	c.eat()
	check(c.new_mixes == (["ricochet/sticky", "sticky_shell"] as Array[String]), "found both (%s)" % [c.new_mixes])
	check("each bounce sticks enemies for 1.4 s" in c.meal_lines()[0] and "Sticky Shell!" in c.meal_lines()[0], "text (%s)" % [c.meal_lines()])
	check(Data.twist_value("ricochet", 20) == 6.0, "there's a limit")


## Recipes that need a trait.
func _test_pressed() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	var pressed: Array = Data.story.chapters.back().recipes
	for id: String in pressed:
		var needed := Data.mix_trait(id)
		check(Data.traits.traits.has(needed.id) and Data.mod_of(needed.id) != "" and needed.on != Data.twists.recipes[id].riddle_for, "%s: nobody has to guess the one with the trait" % id)
	check(pressed.size() == 6 and Data.twists.recipes.keys().all(func(id: String) -> bool: return Data.mix_trait(id).is_empty() != (id in pressed)), "six of them")
	# The same without the trait is nothing.
	for item: String in ["drumstick:3", "drumstick:3:heirloom", "drumstick:3:smoked", "carrot:1", "onion:1"]:
		c.add(item, 5)
	for item: String in ["drumstick:3", "drumstick:3:smoked", "drumstick:3:heirloom"]:
		c.place(item, "main_dish/protein/0")
		c.place("carrot:1", "main_dish/extra/0")
		c.place("onion:1", "main_dish/topping/0")
		c.eat()
		check(c.has_mix("main_dish", "sunday_roast") == ("heirloom" in item), "%s %s" % [item, "works" if "heirloom" in item else "doesn't"])
	# Clicking it in the station swaps a plain one for the right one.
	c.place("drumstick:3", "main_dish/protein/0")
	var combo := {"mix": "sunday_roast", "dish": "main_dish", "ingredients": Data.mix_ingredients("sunday_roast")}
	check(c.place_combo(combo) and c.slotted["main_dish/protein/0"] == "drumstick:3:heirloom", "it takes the Heirloom one, because it says so")
	# Pages.
	c.known_mixes.clear()
	check(not c.untold().has("sunday_roast") and c.untold(["twin"]).has("sunday_roast") and not c.untold(["twin"]).has("kimchi"), "only where the trait grows")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	run.nights = 5
	run.rumor = true
	var found := func(spore: Dictionary) -> int:
		run.planted = spore
		return range(1000).filter(func(_i: int) -> bool: return run.hidden_page(rng) in pressed).size()
	check(found.call({}) == 0 and found.call({"level": 1, "mods": ["crowded"]}) == 0, "never without")
	var often: int = found.call({"level": 1, "mods": ["twin"]})
	check(often > 550 and often < 720, "often with it (%d)" % often)
	run.planted = {}
	check(c.book().size() == 30 and not c.pressed, "the book keeps quiet about them")
	run.critic_wins = 1
	check(c.book().size() == 36 and c.page("kimchi").text == "Grows with a Famine Spore", "until the Mycelium is awake (%s)" % c.page("kimchi").text)
	c.read_page("sunday_roast")
	check(c.page("sunday_roast").names == (["Heirloom Drumstick", "?", "Onion"] as Array[String]) and "Heirloom Drumstick and Onion" in c.page_text("sunday_roast"), "a page tells you which one (%s)" % c.page_text("sunday_roast"))
	c.read_page("leftover_pie")
	check(c.page("leftover_pie").names == (["Flour", "?", "Leftover anything"] as Array[String]), "or that it can be any (%s)" % [c.page("leftover_pie").names])
	# Kimchi: the trait survives getting better, and so does the recipe.
	c.clear_meal()
	for item: String in ["garlic:3:fermented", "chili:1", "onion:1", "clam:1", "honey:1", "egg:1", "flour:1", "honey:3:leftover"]:
		c.add(item, 9)
	c.place("garlic:3:fermented", "side/spice/0")
	c.place("chili:1", "side/spice/1")
	c.place("onion:1", "side/base/0")
	c.place("clam:1", "main_dish/protein/0")
	c.eat()
	var before := c.twist("main_dish", "ricochet")
	check(c.has_mix("side", "kimchi") and c.ferment() and c.twist("main_dish", "ricochet") > before, "a miniboss makes all of it better")
	for i in 5:
		c.age()
	check(c.has_mix("side", "kimchi") and c.ferment() and c.risen == 2, "as often as there are any")
	c.clear_meal()
	check(c.risen == 0 and not c.ferment(), "until the run ends")
	# Leftover Pie: that meal had a Main Dish and a Side.
	var pie := func(also: String) -> void:
		c.place("egg:1", "dessert/base/0")
		c.place("flour:1", "dessert/texture/0")
		c.place("honey:3:leftover", "dessert/sweetener/0")
		if also != "":
			c.place(also, "main_dish/protein/0")
		c.eat()
	c.place("clam:1", "main_dish/protein/0")
	c.place("onion:1", "side/base/0")
	c.eat()
	c.clear_meal()
	pie.call("")
	check(c.kept == "main_dish" and c.meal["main_dish/protein/0"] == "clam:1" and not c.meal.has("side/base/0") and c.twist("main_dish", "ricochet") > 0.0, "one dish is still from last time (%s)" % c.meal)
	check(c.count("honey:3") >= 1 and "from your last meal" in c.meal_names()[0], "and says so (%s)" % [c.meal_names()])
	var plain := c.count("honey:3")
	pie.call("egg:1")
	check(c.kept == "" and c.count("honey:3") == plain + 1, "nothing left of a Side that wasn't there")
	c.clear_meal()
	SaveFile.store(run, "user://test_pressed.json", true)
	var again := RunState.new()
	SaveFile.restore(again, "user://test_pressed.json")
	check(again.cooking.last_meal == c.last_meal and not c.last_meal.is_empty(), "and it's saved")
	DirAccess.remove_absolute("user://test_pressed.json")
	# Forager's Plate.
	c.clear_meal()
	for item: String in ["mushroom:3:wild", "peas:1"]:
		c.add(item)
	c.place("mushroom:3:wild", "main_dish/protein/0")
	c.place("honey:1", "main_dish/topping/0")
	c.place("peas:1", "main_dish/carb/0")
	c.eat()
	c.grow_wild(rng)
	check(c.has_mix("main_dish", "foragers_plate"), "a Wild Mushroom")
	for i in 20:
		var offer := c.forage(rng)
		check(offer.to[0] != offer.to[1] and offer.from in c.flavors("main_dish") and not offer.to.any(func(id: String) -> bool: return id in c.flavors("main_dish")), "two new ones (%s)" % offer)
		c.turn_flavor(offer.from, offer.to[i % 2])
		check(offer.to[i % 2] in c.flavors("main_dish") and not offer.from in c.flavors("main_dish") and c.foraged.size() == 1, "one becomes the other")
	check(c.has_mix("main_dish", "foragers_plate"), "and it's still that dish")
	c.eat()


func _test_recipes() -> void:
	_test_pressed()
	var names := {}
	for id: String in Data.twists.recipes:
		var recipe: Dictionary = Data.twists.recipes[id]
		names[recipe.name] = true
		var ids := Data.mix_ingredients(id)
		check(recipe.riddle_for in ids and recipe.riddle != "" and ids.size() in [2, 3], "%s has a riddle" % id)
		check(not " " + str(Data.ingredients[recipe.riddle_for].name).to_lower() in " " + recipe.riddle.to_lower(), "that doesn't give it away")
	check(names.size() == 36, "thirty-six recipes")
	for id: String in RunState.favor_ingredients():
		check(Data.biome_of(id) != "" and id not in Data.rare(), "%s can be found" % id)
	# Every ingredient counts, and only in its own dish.
	var c := Pantry.fill(RunState.new()).cooking
	for id: String in ["egg", "flour", "cheese", "tomato", "paprika"]:
		c.add(id + ":1", 5)
	c.place("egg:1", "main_dish/protein/0")
	c.place("cheese:1", "main_dish/extra/0")
	c.eat()
	check(not c.known_mixes.has("carbonara"), "not without flour")
	for slot: String in ["protein/0:egg", "topping/0:tomato", "spice/0:paprika"]:
		c.place(slot.get_slice(":", 1) + ":1", "main_dish/" + slot.get_slice(":", 0))
	c.eat()
	check(not c.known_mixes.has("shakshuka"), "not in another dish")
	# A page: secret, then a riddle, then all of it.
	check(c.page("carbonara").name == "???" and c.untold().has("carbonara"), "a secret")
	c.read_page("carbonara")
	var page := c.page("carbonara")
	check(page.ingredients == (["", "flour", "cheese"] as Array[String]) and page.text == Data.twists.recipes.carbonara.riddle and not c.untold().has("carbonara"), "a riddle (%s)" % page)
	check(c.told_recipes("main_dish") == (["carbonara"] as Array[String]) and c.told_recipes("dessert").is_empty(), "for its dish")
	c.place("egg:1", "main_dish/protein/0")
	c.place("cheese:1", "main_dish/extra/0")
	c.place("flour:1", "main_dish/carb/0")
	check(not "Carbonara" in str(c.story("main_dish")), "the station keeps the secret until you eat it")
	c.eat()
	page = c.page("carbonara")
	check(page.is_known and page.ingredients[0] == "egg" and "pulls everyone" in page.text and c.told_recipes("main_dish").is_empty() and c.recipes_cooked() == 1, "cooked")
	c.send_back("main_dish")
	check(not c.has_mix("main_dish", "carbonara"), "nothing while it's sent back")
	# Whether a dungeon has a page.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var run := Pantry.fill(RunState.new())
	var often := func(level: int) -> int:
		run.planted = {} if level == 0 else {"level": level, "mods": ["twin"]}
		return range(1000).filter(func(_i: int) -> bool: return run.hidden_page(rng) != "").size()
	var normal: int = often.call(0)
	check(absi(normal - 400) < 60 and often.call(10) > 720, "you never know, but harder Spores have more (%d)" % normal)
	run.planted = {}
	run.rumor = true
	check(often.call(0) == 1000, "a rumor is always true")
	run.nights = 1
	check(run.hidden_page(rng) == "", "not in the first runs")
	run.nights = 5
	run.ask_favor(rng)
	check(run.favor.is_empty(), "one rumor at a time")
	for id: String in Data.twists.recipes:
		run.read_page(id)
	run.rumor = false
	run.ask_favor(rng)
	check(run.hidden_page(rng) == "" and run.favor.is_empty(), "until you have them all")
	# Where it is.
	for i in 40:
		var plan: FloorPlan = FloorPlan.with_dungeon(rng)
		if not plan.hide_page(rng, "popcorn"):
			check(plan.rooms.values().all(func(room: FloorPlan.RoomInfo) -> bool: return room.kind != FloorPlan.Kind.PAGE), "or none")
			continue
		var cells := plan.dungeon_cells().filter(func(cell: Vector2i) -> bool: return plan.rooms[cell].kind == FloorPlan.Kind.PAGE)
		check(cells.size() == 1 and plan.dungeon_cells().size() == 18, "one room of the 18")
		var place := plan.rooms[cells[0]]
		check(place.recipe == "popcorn" and not place.cleared and not place.elite and cells[0] != FloorPlan.ENTRANCE, "that isn't something else already")
		for cell in plan.dungeon_cells():
			if plan.rooms[cell].kind == FloorPlan.Kind.SAFE:
				check(cells[0] not in plan.way_to(cell), "you can go home without meeting it")
	# The story and the guardians know all of them.
	var told: Array = []
	for chapter: Dictionary in Data.story.chapters:
		told.append_array(chapter.recipes)
	for list: Array in [told, Data.guardians.keys(), Data.story.brings.keys()]:
		list.sort()
		var all: Array = Data.twists.recipes.keys()
		all.sort()
		check(list == all, "every recipe, once (%s)" % [list])
	for id: String in Data.guardians:
		check(ResourceLoader.exists("res://art/characters/%s.png" % Data.guardians[id].look) and Data.ingredients.has(Data.guardians[id].drops), "%s has a look" % id)
	check(Data.opening.page in told, "so does the first one")


func _test_spores() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var qualities := [0, 0, 0]
	for i in 1000:
		var spore := Spore.make(rng, 1 + i % 5)
		qualities[spore.mods.size() - 1] += 1
		check(spore.level == 1 + i % 5 and spore.mods.all(func(id: String) -> bool: return spore.mods.count(id) == 1), "different modifiers")
	check(qualities[0] > 540 and qualities[1] > 240 and qualities[2] > 60, "better ones are rarer (%s)" % [qualities])
	var secret := {"level": 5, "mods": ["twin", "famine", "volatile"]}
	check(Spore.mod_names(secret) == "Twin, Famine, ???" and Spore.mod_names(secret, true) == "Twin, Famine, Volatile", "Prime ones keep a secret")
	check(Spore.title(secret) == "Level 5 Prime Spore" and Spore.title({"level": 2, "mods": ["twin"]}) == "Level 2 Table Spore", "title")
	var last := Spore.rules({})
	check(last.health == 1.0 and last.damage == 1.0 and last.elites == 2 and last.refills == 1 and last.luck == 0 and last.extra == 0, "without one, nothing changes")
	for level in range(1, 11):
		var rules := Spore.rules({"level": level, "mods": ["twin"]})
		check(rules.health > last.health and rules.damage >= last.damage and rules.luck > last.luck and rules.extra > last.extra, "level %d is harder and better" % level)
		check(Spore.level_text(level) != "", "and says so")
		last = rules
	var both := Spore.rules({"level": 3, "mods": ["restless", "caffeinated", "crowded"]})
	check(both.refills == 4 and both.refills_deep == 4 and both.quick == 1.25 and both.extra == 60 and both.enemies == 2 and both.elites == 3, "level and modifiers add up")
	for level in range(1, 11):
		for boss: bool in [false, true]:
			for i in 30:
				var spore := Spore.make(rng, level, 0, boss)
				check(spore.mods.size() >= (3 if level == 10 else 2 if level >= 8 else 1), "level %d has enough modifiers" % level)
				check(Spore.is_boss(spore) == boss and spore.mods.all(func(id: String) -> bool: return (Data.spores.boss_mods if boss else Data.spores.mods).has(id)), "of its own kind")
				check(Spore.restored(JSON.parse_string(JSON.stringify(spore))) == spore, "and survives a save")
				if boss:
					check(Spore.boss_text(spore) != "" and Spore.title(spore).ends_with("Boss Spore"), "and says what it does")
	check(Spore.restored({"level": 3, "mods": ["twin"], "boss": true}).is_empty(), "no mixing")
	check(Data.spores.boss_mods.keys().all(func(id: String) -> bool: return not Data.spores.mods.has(id)), "ids are unique")
	var plain := Spore.boss_rules({})
	check(plain.health == 1.0 and plain.damage == 1.0 and plain.drops == 6 and plain.rares == 0 and plain.spores == 0 and plain.gifts == 0, "without one the Critic is as always")
	var hard := Spore.boss_rules({"level": 10, "mods": ["impatient", "picky", "vintage"], "boss": true})
	check(is_equal_approx(hard.health, 2.14) and hard.damage == 1.2 and hard.sap == 50 and hard.quick == 2.0 and hard.drops == 13 and hard.rares == 3 and hard.spores == 2 and hard.gifts == 1, "level 10 (%s)" % hard)
	check(Data.spores.levels.size() == int(Data.spores.highest) + 1, "a row for every level")
	# Planting, feeding and taking back.
	var run := Pantry.fill(RunState.new())
	check(not run.is_mycelium_awake() and not run.feed("honey:2"), "asleep")
	run.spores.assign([{"level": 1, "mods": ["twin"]}, {"level": 2, "mods": ["famine"]}])
	run.plant(1)
	check(run.planted.level == 2 and run.spores.size() == 1, "plant")
	run.plant(0)
	check(run.planted.level == 1 and run.spores.size() == 1 and run.spores[0].level == 2, "swap")
	run.cooking.add("ice:2")
	check(not run.feed("ice:2") and not run.feed("crab:2"), "nothing rare, and nothing you don't have")
	check(run.feed("honey:2") and run.feed("honey:2") and run.feed("salt:2") and not run.feed("salt:2"), "three at most")
	check(run.cooking.count("honey:2") == 2, "from stock")
	run.take_back(0)
	check(run.cooking.count("honey:2") == 3 and run.fed.size() == 2, "take one back")
	var path := "user://test_rules_spores.json"
	run.critic_wins = 1
	SaveFile.store(run, path, true)
	var loaded := Pantry.fill(RunState.new())
	SaveFile.restore(loaded, path)
	check(loaded.spores.size() == 2 and loaded.planted.is_empty() and loaded.cooking.count("honey:2") == 4 and loaded.cooking.count("salt:2") == 4, "a save gives everything back")
	check(loaded.spores.has({"level": 1, "mods": ["twin"]}), "just as it was")
	run.spores.append({"level": 5, "mods": ["picky"], "boss": true})
	run.spores.append({"level": 2, "mods": ["flambe"], "boss": true})
	run.plant(run.spores.size() - 1)
	run.plant(run.spores.size() - 1)
	check(run.planted_boss.level == 5 and run.planted.level == 1 and run.spores.size() == 2, "a boss Spore has its own place")
	run.boss_level = 4
	check(run.deepest() == 5, "beating level 4 opens nothing")
	run.boss_level = 5
	check(run.deepest() == 10, "level 5 opens the rest")
	SaveFile.store(run, path, true)
	SaveFile.restore(loaded, path)
	check(loaded.boss_level == 5 and loaded.spores.size() == 4 and loaded.planted_boss.is_empty(), "both are saved")
	run.use_boss_spore()
	run.spores.pop_back()
	run.use_spore()
	SaveFile.store(run, path, true)
	SaveFile.restore(loaded, path)
	check(loaded.spores.size() == 1 and loaded.cooking.count("honey:2") == 3, "but not once it's used")
	for text: String in ['{"stock": {}, "critic_wins": 2}', '{"stock": {}, "critic_wins": 1, "spores": [5, {}, {"level": 11, "mods": ["twin"]}, {"level": 1, "mods": ["gone"]}, {"level": 4, "mods": ["twin", "gone"]}]}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		check(SaveFile.restore(loaded, path) and loaded.spores.size() == 1, "an old save gets its first one, and a broken one is skipped (%s)" % [loaded.spores])
	DirAccess.remove_absolute(path)
	run.dig_up()
	run.start()
	for i in 3:
		run.collect_spore({"level": 1, "mods": ["twin"]})
	check(run.spores.size() == 1, "not safe yet")
	run.die(rng)
	check(run.spores.size() == 3 and run.spore_bag.is_empty(), "dying keeps half, rounded up")
	run.start()
	run.collect_spore({"level": 1, "mods": ["twin"]})
	run.extract()
	check(run.spores.size() == 4, "getting out keeps all")


func _test_grown_floors() -> void:
	var rng := RandomNumberGenerator.new()
	var fed_share := {"none": 0, "table": 0, "prime": 0}
	var started := Time.get_ticks_msec()
	for i in 40:
		rng.seed = i
		for how: String in fed_share:
			var fed: Array[String] = []
			if how != "none":
				fed.assign(["crab:1", "salt:1", "crab:1"] if how == "table" else ["crab:3", "salt:3", "corn:3"])
			var plan: FloorPlan = FloorPlan.with_dungeon(rng, {"level": 1, "mods": ["twin"]}, fed)
			fed_share[how] += plan.biome_cells("shore").size()
			check(how == "none" or "shore" in plan.biomes, "what it was fed with is sure to be there")
	check(fed_share.prime > fed_share.none * 1.25 and fed_share.table > fed_share.none * 1.05, "feeding gets you more of a biome (%s)" % fed_share)
	print("Shore rooms out of 18: %.1f normally, %.1f fed Table, %.1f fed Prime" % [fed_share.none / 40.0, fed_share.table / 40.0, fed_share.prime / 40.0])
	for i in 40:
		rng.seed = i
		var fed: Array[String] = ["bread:1"]
		var plan: FloorPlan = FloorPlan.with_dungeon(rng, {"level": 4, "mods": ["overgrown", "famine", "restless"]}, fed)
		check(plan.rules.favored == "cellar" and plan.biome_cells("cellar").size() >= 9, "Overgrown: half the rooms or more, where it was fed")
		check(plan.dungeon_cells().size() == 18 and plan.dungeon_cells().all(func(cell: Vector2i) -> bool: return plan.rooms[cell].stew == null), "Famine: no stockpots")
		check(plan.dungeon_cells().filter(func(cell: Vector2i) -> bool: return plan.rooms[cell].elite).size() == 3, "a third elite room")
		for cell in plan.dungeon_cells():
			plan.rooms[cell].visited = true
			plan.rooms[cell].cleared = true
		check(plan.refill(rng, FloorPlan.ENTRANCE, FloorPlan.HOME).size() == 4, "Restless: twice as many fill up")
	print("160 dungeons in %d ms" % (Time.get_ticks_msec() - started))


func _test_spore_loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var last_amount := 0.0
	var last_prime := 0.0
	for level in 11:
		var rules := Spore.rules({"level": level, "mods": []})
		var amount := 0.0
		var prime := 0.0
		for i in 3000:
			for item in Loot.roll(rng, 5, "crab", false, "shore", rules):
				amount += 1.0
				prime += float(Data.quality_of(item) == 3)
		check(amount > last_amount and prime / amount > last_prime, "level %d drops more and better (%.2f, %.2f)" % [level, amount / 3000, prime / amount])
		last_amount = amount
		last_prime = prime / amount
		var rare := 0
		for i in 1000:
			var item := Loot.roll_rare(rng, 5, rules, "miniboss")
			rare += int(item != "")
			check(item == "" or item.get_slice(":", 0) in Data.rare(level), "only rare ones of that level")
		check(rare == (1000 if level >= 5 else 0), "rare ones only from level 5 (%d at %d)" % [rare, level])
	check(Spore.next_level(rng, 0, false, 5) == 1 and Spore.next_level(rng, 0, true, 5) == 1, "regular dungeons give level 1")
	check(Spore.next_level(rng, 3, true, 5) == 4 and Spore.next_level(rng, 5, true, 5) == 5, "all minibosses give the next, up to 5")
	check(Spore.next_level(rng, 5, true, 10) == 6 and Spore.next_level(rng, 10, true, 10) == 10 and Spore.next_level(rng, 7, true, 5) == 7, "and up to 10 once that is open")
	var higher := 0
	for i in 1000:
		higher += Spore.next_level(rng, 2, false, 5) - 2
	check(absi(higher - 300) < 60, "sometimes one higher anyway (%d)" % higher)


func _test_rare() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	eat(c, {"main_dish/protein/0": "clam:1", "main_dish/topping/0": "truffle_oil:2", MAIN: "chili:1"})
	check(run.twist("main_dish", "ricochet") == 3.0 and is_equal_approx(run.twist("main_dish", "fire_patch"), 3.5), "Truffle Oil adds two levels to form and flavor (%s, %s)" % [run.twist("main_dish", "ricochet"), run.twist("main_dish", "fire_patch")])
	eat(c, {"main_dish/topping/0": "truffle_oil:3"})
	check(c.twist("main_dish", "ricochet") == 0.0, "alone it does nothing")
	eat(c, {"main_dish/topping/0": "dark_chocolate:3"})
	check(run.stat("attack_damage") == 34.0 and run.stat("max_health") == 80.0, "Dark Chocolate hits hard and costs health")
	eat(c, {"main_dish/topping/0": "dark_chocolate:1", "main_dish/extra/0": "dark_chocolate:1", "appetizer/topping/0": "dark_chocolate:1", "side/base/0": "dark_chocolate:1"})
	check(run.stat("max_health") == 10.0, "but never kills you (%s)" % run.stat("max_health"))
	eat(c, {MAIN: "saffron:2"})
	check(run.twist("main_dish", "feast") == 3.0 and "heal you 3 per kill" in c.meal_lines()[0], "Saffron (%s)" % [c.meal_lines()])
	eat(c, {"main_dish/protein/0": "steak:3", "side/base/0": "steak:1"})
	check(run.stat("finish") == 16.0 and run.stat("max_health") == 130.0, "Aged Steak")
	eat(c, {MAIN: "cinnamon:2"})
	check(run.stat("second_wind") == 35.0, "Cinnamon")
	var vitals := Vitals.new(100.0)
	vitals.last_chance = 35.0
	vitals.apply_effect("fire")
	vitals.damage(500.0)
	check(vitals.health == 35.0 and vitals.active_effects().is_empty(), "gets you up once")
	vitals.damage(500.0)
	check(vitals.is_dead(), "but only once")
	for i in 30:
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var plan: FloorPlan = FloorPlan.with_dungeon(rng, {"level": 8, "mods": ["twin", "volatile"]})
		var elites := plan.dungeon_cells().filter(func(cell: Vector2i) -> bool: return plan.rooms[cell].elite)
		check(elites.size() == 3 and elites.all(func(cell: Vector2i) -> bool: return plan.rooms[cell].mod in ["caffeinated", "crowded"]), "level 8 elites have another modifier")
		check(plan.dungeon_cells().all(func(cell: Vector2i) -> bool: return plan.rooms[cell].elite or plan.rooms[cell].mod == ""), "and nobody else")
	for id in Data.rare():
		check(Data.biome_of(id) == "", id + " comes from no biome")
	for id: String in Data.ingredients:
		check(id in Data.rare() or Data.biome_of(id) != "", id + " comes from a biome")


func _test_vitals() -> void:
	var v := Vitals.new(50.0)
	var deaths := [0]
	v.died.connect(func() -> void: deaths[0] += 1)
	v.apply_effect("fire")
	for i in 240:
		v.tick(1.0 / 60.0)
	check(v.health == 38.0 and v.active_effects().is_empty(), "fire does 12, then stops")
	# Hit again every 0.4 s: fire must still tick, at the same rate.
	for i in 5:
		v.apply_effect("fire")
		v.tick(0.4)
	check(v.health == 30.0, "refreshing fire doesn't stack or stall (%s)" % v.health)
	v.set_max_health(20.0)
	check(v.health == 20.0, "health is capped")
	var poisoned := Vitals.new(100.0)
	for i in 6:
		poisoned.apply_effect("poison")
	check(poisoned.stacks("poison") == 4, "poison stacks to 4")
	poisoned.tick(0.5)
	check(poisoned.health == 96.0, "poison does one per stack")
	# The first effect kills, which clears the others while they are still being worked through.
	var burning := Vitals.new(1.0)
	var burn_deaths: Array[int] = []
	burning.died.connect(func() -> void: burn_deaths.append(1))
	burning.apply_effect("fire")
	burning.apply_effect("poison")
	burning.tick(10.0)
	check(burning.is_dead() and burn_deaths.size() == 1 and burning.active_effects().is_empty(), "dying from one of two effects")
	burning = Vitals.new(100.0)
	burning.apply_effect("fire")
	burning.protected = true
	burning.tick(1.0)
	check(burning.damage(50.0) == 0.0 and burning.health == 100.0, "nothing hurts while protected")
	burning.kill()
	check(burning.is_dead(), "except dying with whatever made it")
	# Comes back to life while it's burning and poisoned, like an egg.
	var back := Vitals.new(1.0)
	back.died.connect(func() -> void: back.health = 20.0)
	back.apply_effect("fire")
	back.apply_effect("poison")
	back.tick(0.5)
	check(back.health == 20.0 and back.active_effects().is_empty(), "a second life starts clean (%s)" % back.health)
	var weak := Vitals.new(100.0)
	weak.apply_effect("acid")
	check(weak.damage(20.0) == 25.0 and weak.health == 75.0, "acid adds 25%")
	weak.apply_effect("heal")
	check(weak.active_effects() == (["acid"] as Array[String]), "heal isn't put on the target")
	var tough := Vitals.new(100.0)
	tough.resists.blunt = 10.0
	tough.shield = 15.0
	tough.damage(20.0)
	check(tough.health == 97.0 and tough.shield == 0.0, "armor, then shield, then health")
	tough.set_max_health(110.0)
	check(tough.health == 107.0, "extra health comes filled")
	tough.heal(50.0)
	check(tough.health == 110.0, "healing stops at the maximum")
	v.damage(100.0)
	v.damage(5.0)
	v.tick(5.0)
	check(v.health == 0.0 and deaths[0] == 1, "dies once")


func _test_elements() -> void:
	var v := Vitals.new(100.0)
	v.resists = {"fire": 50.0, "cold": -50.0, "poison": 100.0}
	check(v.damage(10.0, {"fire": 1.0}) == 5.0 and v.damage(10.0, {"cold": 1.0}) == 15.0, "resistance, and less than none")
	check(v.damage(10.0, {"poison": 1.0}) == 2.5, "never more than 75%")
	check(v.damage(10.0, {"blunt": 0.5, "fire": 0.5}) == 7.5, "half and half")
	check(v.damage(1000.0, {"blunt": 1.0}, 60.0) == 60.0, "at most this much at once")
	v = Vitals.new(100.0)
	v.shield = 50.0
	v.damage(20.0, {"arcane": 0.5, "blunt": 0.5})
	check(v.shield == 40.0 and v.health == 90.0, "arcane goes through a shield")
	v.healing = 0.5
	v.heal(10.0)
	check(v.health == 95.0, "healing less")
	v.shield = 0.0
	v.resists.fire = 50.0
	v.apply_effect("scorched", 0.4)
	v.tick(3.0)
	check(is_equal_approx(v.health, 94.0), "resistance counts for what burns on too (%s)" % v.health)
	var hit := Hit.new(10.0).of("fire", true)
	check(hit.times(2.0).kind == "fire" and hit.times(2.0).lingers, "a copy is of the same kind")
	# Every kind can be protected from, by food you can find, in at least a Side and a Drink.
	for kind: String in Data.elements.kinds:
		var stat: String = Data.elements.kinds[kind].stat
		check(Data.balance.player.stats.has(stat) and (kind == "blunt" or Data.elements.kinds[kind].has("place")), kind)
		for dish: String in ["side", "drink"]:
			var having := Data.ingredients.keys().filter(func(id: String) -> bool: return Data.ingredients[id].effects.get(dish, {}).get("stats", {}).has(stat))
			check(having.size() >= 4 or (kind == "blunt" and dish == "drink"), "%s in a %s (%d)" % [stat, dish, having.size()])
	check(Data.elements.biomes.keys().all(func(biome: String) -> bool: return Data.biomes.has(biome) and Data.elements.kinds.has(Data.elements.biomes[biome])), "biomes")
	var run := Pantry.fill(RunState.new())
	eat(run.cooking, {"side/base/0": "crab:3"})
	run.dungeon = Spore.rules({"level": 8, "mods": ["twin"]})
	check(run.defense("blunt") == run.stat("armor") - 30.0 and run.defense("fire") == -30.0, "deep down you're weaker")


func _test_rolls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seen := {}
	for level in range(1, 11):
		for i in 120:
			var boss := i % 3 == 0
			var spore := Spore.make(rng, level, 0, boss)
			var most: int = spore.mods.size() + int(level >= 6)
			check(spore.rolls.size() == most, "one for each modifier, one more from level 6 (%s)" % spore)
			var kinds: Array = spore.rolls.keys().filter(func(id: String) -> bool: return Data.spores.rolls[id].has("kind"))
			check(kinds.size() <= (2 if level >= 9 else 1), "two elements only at the end")
			var plain := {"level": level, "mods": spore.mods}
			if boss:
				plain.boss = true
			var with: Dictionary = Spore.boss_rules(spore) if boss else Spore.rules(spore)
			var without: Dictionary = Spore.boss_rules(plain) if boss else Spore.rules(plain)
			for id: String in spore.rolls:
				seen[id] = true
				var text := Spore.roll_text(spore, id)
				check(str(spore.rolls[id]) in text.danger and str(spore.rolls[id]) in text.short and text.reward != "" and "%d" not in text.reward, "says what it does (%s)" % text)
				var alone := plain.duplicate()
				alone.rolls = {id: spore.rolls[id]}
				var one: Dictionary = Spore.boss_rules(alone) if boss else Spore.rules(alone)
				var better: Array = ["extra", "luck", "traits", "more_rares", "elite_spores", "drops"].filter(func(what: String) -> bool: return one.get(what, 0.0) > without.get(what, 0.0))
				var worse: Array = ["health", "damage", "quick", "boss_health", "sap", "heal"].filter(func(what: String) -> bool: return one[what] > without[what])
				check(better.size() == 1 and (worse.size() == 1 or one.kinds.size() == 1), "each is worse and pays for it (%s: %s %s)" % [id, better, worse])
				if "traits" in better:
					check(Data.traits.percent[level] >= 10, "traits only where they drop")
				if "more_rares" in better:
					check(not Data.rare(level).is_empty(), "rare food only where it drops")
			check(with.health >= without.health and with.sap <= 95.0, "all together")
	check(seen.size() == Data.spores.rolls.size(), "all of them happen")
	check(not Spore.restored({"level": 3, "mods": ["twin"]}).has("rolls"), "older ones stay as they were")
	var odd := Spore.restored({"level": 3, "mods": ["twin"], "rolls": {"tough": 9999, "gone": 5, "quick": "fast"}})
	check(odd.rolls == {"tough": 60}, "broken ones are put right (%s)" % odd)


func _test_web() -> void:
	var web := Data.passives
	check(web.passives.size() == 33 and Web.links.size() == 33, "33 passives")
	check(web.corners.keys().all(func(chef: String) -> bool: return Data.chefs.has(chef) and web.corners[chef].size() == 7) and web.corners.size() == Data.chefs.size(), "a corner for every chef")
	for id: String in web.passives:
		check(ResourceLoader.exists("res://art/%s.png" % web.passives[id].icon), id + " has a picture")
		check(web.passives[id].text != "" and Web.links[id].size() > 0, id + " says what it does and is linked")
	for chef: String in Data.chefs:
		var steps := {Web.start_of(chef): 1}
		for id: String in steps:  # grows along the way
			for next: String in Web.links[id]:
				if not steps.has(next):
					steps[next] = steps[id] + 1
		check(steps.size() == 33, chef + " can get everywhere")
		for id: String in web.middle.values():
			check(steps[id] == 6, "%s is six steps from %s (%d)" % [id, chef, steps[id]])
	check(Web.points(0) == 0 and Web.points(14) == 0 and Web.points(15) == 1 and Web.points(35) == 2 and Web.points(100000) == 12, "points")
	check(Web.progress(20) == [5, 20] and Web.progress(100000).is_empty(), "and how far the next one is")
	var run := Pantry.fill(RunState.new())
	run.deeds = 60
	check(run.passive_points() == 3, "three points for 60")
	check(not run.switch_passive("tempo") and run.learn_problem("tempo") != "", "you start in your own corner")
	check(run.switch_passive("encore") and run.switch_passive("tempo") and run.switch_passive("offbeat"), "and go on from there")
	check(not run.switch_passive("rest") and run.points_left() == 0, "as long as you have points")
	check(not run.switch_passive("encore") and run.switch_passive("offbeat") and run.path() == ["encore", "tempo"], "only the last ones can go back")
	run.choose_chef("enoki")
	check(run.path().is_empty() and run.points_left() == 3 and run.switch_passive("flourish"), "each chef has their own path")
	var path := "user://test_rules_web.json"
	SaveFile.store(run, path, true)
	var other := RunState.new()
	SaveFile.restore(other, path)
	check(other.deeds == 60 and other.path() == ["flourish"] and other.paths.button == ["encore", "tempo"], "paths are saved (%s)" % other.paths)
	DirAccess.remove_absolute(path)
	check(Web.restored(["encore", "chorus", "gone", 5], "button", 9) == ["encore"], "what no longer fits is given back")
	check(Web.restored(["offbeat", "tempo", "encore"], "button", 2) == ["encore", "tempo"], "and no more than your points")
	var before := run.growth()
	eat(run.cooking, {"main_dish/protein/0": "egg:2", MAIN: "chili:2"})
	check(run.growth() > before + 2, "finding things out counts (%d)" % (run.growth() - before))
	before = run.growth()
	eat(run.cooking, {"main_dish/protein/0": "egg:2", MAIN: "chili:2"})
	check(run.growth() == before, "but only once")


func _test_traits() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	check(Data.is_item("egg:3:smoked") and not Data.is_item("egg:2:smoked") and not Data.is_item("egg:3:gone") and not Data.is_item("egg:3:"), "only Prime ones have a trait")
	check(Data.item_name("egg:3:smoked") == "Smoked Egg" and Data.trait_of("egg:3") == "" and Data.trait_of("egg:3:wild") == "wild", "names")
	for id: String in Data.traits.traits:
		check(Data.traits.mods.values().has(id) and Data.traits.traits[id].text != "", id + " comes from a modifier")
	for mod: String in Data.traits.mods:
		check(Data.spores.mods.has(mod), mod + " exists")
	# Heirloom: like two of the same.
	eat(c, {"main_dish/spice/0": "chili:3"})
	var one := run.stat("attack_damage")
	var level: int = c._active.main_dish.flavors.values()[0]
	eat(c, {"main_dish/spice/0": "chili:3:heirloom"})
	var both := run.stat("attack_damage")
	eat(c, {"main_dish/spice/0": "chili:3", "main_dish/spice/1": "chili:3"})
	check(both == run.stat("attack_damage") and both > one or c._active.main_dish.flavors.values()[0] > level, "Heirloom counts twice (%s, %s)" % [one, both])
	# Smoked and Dark Roast: reactions see one more tag.
	check("heat" in Data.tags_of("egg:3:smoked") and "heat" not in Data.tags_of("egg:3") and "bitter" in Data.tags_of("egg:3:dark_roast"), "Smoked and Dark Roast")
	var more := 0
	for id: String in Data.pantry():
		for slot: String in Data.slots:
			if Data.dish_of(slot) == "main_dish" and Data.fits(id + ":3", slot):
				for other: String in ["main_dish/spice/1", "main_dish/protein/0"]:
					for with in ["egg:3", "chili:3", "salt:3"]:
						if other != slot and Data.fits(with, other):
							var contents: Dictionary[String, String] = {slot: id + ":3", other: with}
							var plain: Array = Recipe.totals(contents, Data.reactions.keys()).main_dish.reactions
							contents[slot] = id + ":3:smoked"
							more += int(Recipe.totals(contents, Data.reactions.keys()).main_dish.reactions.size() > plain.size())
	check(more > 0, "a Smoked one makes reactions that the plain one doesn't (%d)" % more)
	# Fermented: from Table to beyond Prime.
	eat(c, {"main_dish/spice/0": "chili:1"})
	var table := run.stat("attack_damage")
	eat(c, {"main_dish/spice/0": "chili:3"})
	var prime := run.stat("attack_damage")
	eat(c, {"main_dish/spice/0": "chili:3:fermented"})
	check(run.stat("attack_damage") == table, "Fermented starts like Table")
	var seen: Array[float] = []
	for i in 15:
		c.age()
		seen.append(run.stat("attack_damage"))
	check(seen[1] == table and seen[2] > table and seen[5] == prime and seen[8] > prime and seen[11] > seen[8] and seen[14] == seen[11], "and ends beyond Prime (%s)" % [seen])
	eat(c, {"main_dish/spice/0": "chili:3:fermented"})
	check(run.stat("attack_damage") == table, "every meal starts over")
	# Leftover.
	var count := c.count("chili:3")
	eat(c, {"main_dish/spice/0": "chili:3:leftover"})
	check(c.count("chili:3") == count + 1 and c.count("chili:3:leftover") == 0, "Leftover comes back once, as a plain one")
	# Wild.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	eat(c, {"main_dish/protein/0": "egg:3:wild"})
	check(c.flavors("main_dish").is_empty() and c.wild.is_empty(), "Wild does nothing before the first room")
	var tasted := {}
	var last := ""
	for i in 12:
		var like := c.grow_wild(rng)
		var now: Array = c.flavors("main_dish")
		check(like.size() == 1 and now.size() == 1 and now[0] != last, "and another flavor in every room (%s)" % [now])
		last = now[0]
		tasted[last] = true
	check(tasted.size() > 4, "all kinds of them")
	eat(c, {"main_dish/protein/0": "egg:3"})
	check(c.grow_wild(rng).is_empty() and c.flavors("main_dish").is_empty(), "nothing without it")
	# Never used up by itself.
	c.clear_meal()
	c.stock.clear()
	for item: String in ["egg:3:smoked", "chili:3:wild", "egg:1", "chili:1"]:
		c.add(item)
	c.known_reactions["maillard"] = true
	check(c.choices("main_dish/protein/0")[0] == "egg:3:smoked", "in the station, those with a trait come first")
	for combo: Dictionary in c.known_combos("main_dish"):
		c.place_combo(combo)
	check(c.count("egg:3:smoked") == 1 and c.count("chili:3:wild") == 1, "a combo never takes one with a trait")
	# In a stockpot it has to simmer first.
	check(Stew.ready_item({"item": "egg:3:smoked", "rooms": 0}) == "" and "smoked" in Stew.ready_item({"item": "egg:3:smoked", "rooms": 30}), "and a stockpot keeps it (%s)" % Stew.ready_item({"item": "egg:3:smoked", "rooms": 30}))
	var path := "user://test_rules_traits.json"
	run.traits_found.append("smoked")
	SaveFile.store(run, path, true)
	var loaded := RunState.new()
	SaveFile.restore(loaded, path)
	check(loaded.cooking.count("egg:3:smoked") == 1 and "smoked" in loaded.traits_found, "traits are saved")
	DirAccess.remove_absolute(path)


func _test_trait_loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	check(Data.traits.percent.size() == int(Data.spores.highest) + 1, "a chance for every level")
	check(Loot.traits_from(["twin"]) == ["heirloom"] and Loot.traits_from(["twin", "volatile"]) == ["heirloom", "smoked"] and Loot.traits_from(["twin", "crowded"]).size() == 6, "a modifier has its trait, or any")
	for level: int in [0, 1, 5, 6, 10]:
		var rules := Spore.rules({"level": level, "mods": ["famine"]})
		var found := 0
		for i in 4000:
			var item := Loot.with_trait(rng, "egg:3", rules)
			found += int(item != "egg:3")
			check(item in ["egg:3", "egg:3:fermented"], "only the one of its modifier")
		check(absf(found / 40.0 - Data.traits.percent[level]) < 2.0 and (level > 0 or found == 0), "level %d has traits in %.1f%%" % [level, found / 40.0])
		check(Loot.with_trait(rng, "egg:2", rules, true) == "egg:2" and Loot.with_trait(rng, "egg:3", rules, true) == "egg:3:fermented", "never below Prime")


func _test_refining() -> void:
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	c.stock.clear()
	c.add("egg:1", 9)
	check(c.reduce("egg:1") == "" and c.count("egg:1") == 9, "no reducing before the first miniboss")
	c.reducing = true
	for i in 3:
		check(c.reduce("egg:1") == "egg:2", "three Table make a Choice")
	check(c.stock == {"egg:2": 3}, "nothing is left over (%s)" % c.stock)
	check(c.reduce("egg:1") == "" and c.reduce("egg:2") == "egg:3" and c.stock == {"egg:3": 1}, "three Choice make a Prime")
	c.add("egg:3", 2)
	c.add("chili:3:wild", 3)
	check(c.reduce("egg:3") == "" and c.reduce("chili:3:wild") == "", "and that's as far as it goes")
	var path := "user://test_rules_refining.json"
	SaveFile.store(run, path, true)
	var other := RunState.new()
	SaveFile.restore(other, path)
	check(other.cooking.reducing, "reducing is saved")
	var old := FileAccess.open(path, FileAccess.WRITE)
	old.store_string('{"version": 1, "stock": {"beet_heart:1": 1}, "meal": {}}')
	old.close()
	SaveFile.restore(other, path)
	check(other.cooking.reducing, "an older save shows it by what a miniboss dropped")
	old = FileAccess.open(path, FileAccess.WRITE)
	old.store_string('{"version": 1, "stock": {"egg:1": 1}, "meal": {}}')
	old.close()
	SaveFile.restore(other, path)
	check(not other.cooking.reducing, "or that you haven't met one")
	DirAccess.remove_absolute(path)
	# The Curing Table.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var low := {"level": 5, "mods": ["twin"]}
	var good := {"level": 6, "mods": ["twin"]}
	var boss := {"level": 8, "mods": ["company"], "boss": true}
	run.spores.assign([low, boss, good, {"level": 6, "mods": ["twin"]}])
	check(not run.can_cure() and run.cure(rng, "egg:3", good) == "", "not before level 6 is open")
	run.boss_level = 5
	check(run.can_cure() and run.curable() == ["egg:3"] and run.curing_spores().size() == 2, "only plain Primes, and Spores from level 6")
	check(run.cure(rng, "egg:3", low) == "" and run.cure(rng, "egg:3", boss) == "" and run.cure(rng, "chili:3:wild", good) == "" and c.count("egg:3") == 3 and run.spores.size() == 4, "nothing else works or is used up")
	check(run.cure(rng, "egg:3", good) == "egg:3:heirloom" and c.count("egg:3") == 0 and c.count("egg:3:heirloom") == 1 and run.spores.size() == 3, "three and a Spore make one with its trait")
	check("heirloom" in run.traits_found, "which counts as found")
	c.add("egg:3", 2)
	check(run.cure(rng, "egg:3", run.curing_spores()[0]) == "" and run.spores.size() == 3, "two aren't enough")
	var seen := {}
	for i in 60:
		c.add("salt:3", 3)
		run.spores.append({"level": 7, "mods": ["volatile", "famine"]})
		seen[Data.trait_of(run.cure(rng, "salt:3", run.spores[-1]))] = true
	check(seen.keys().size() == 2 and seen.has("smoked") and seen.has("fermented"), "several modifiers: one of theirs (%s)" % [seen.keys()])


func _test_benches() -> void:
	for dish: Dictionary in Data.dishes:
		check(Data.benches.benches.has(dish.id), "%s has a station" % dish.id)
	var homes: Array = Data.benches.benches.values().map(func(bench: Dictionary) -> String: return bench.biome)
	check(Data.biomes.keys().all(func(id: String) -> bool: return homes.count(id) == 1), "one from each biome (%s)" % [homes])
	check([0.0, 0.44, 0.45, 0.72, 0.9, 1.0].map(Cooking.result_of) == [0, 0, 1, 2, 3, 3], "scores")
	var run := Pantry.fill(RunState.new())
	var c := run.cooking
	c.add("garlic:3", 3)
	c.add("egg:3", 1)
	c.place("garlic:3", "main_dish/spice/0")
	c.place("egg:3", "main_dish/protein/0")
	check(not c.can_cook("main_dish") and not c.begin_cooking("main_dish"), "not without the station")
	check(run.find_bench("cobra") == "main_dish" and run.find_bench("cobra") == "" and run.is_open("bench/main_dish") and not run.is_open("bench/side"), "its miniboss leaves it once")
	run.find_bench("beetrice")
	check(not c.can_cook("side") and c.can_cook("main_dish"), "only a dish with something in it")
	var before := c.count("garlic:3")
	check(c.begin_cooking("main_dish") and not c.begin_cooking("main_dish"), "one try")
	check(not c.take_out("main_dish/spice/0") and not c.place("garlic:3", "main_dish/spice/1") and not c.place("garlic:3", "main_dish/spice/0") and not c.move("main_dish/spice/0", "main_dish/spice/1") and c.choices("main_dish/spice/1").is_empty() and c.count("garlic:3") == before, "a cooked dish can't be changed")
	var path := "user://test_rules_benches.json"
	SaveFile.store(run, path, true)
	var other := RunState.new()
	SaveFile.restore(other, path)
	check(other.cooking.cooked == {"main_dish": 0} and other.cooking.slotted.size() == 2 and other.cooking.count("garlic:3") == before and "side" in other.cooking.benches, "quitting halfway gives no second try")
	# What each result is worth.
	var damage: Array[float] = []
	var eggs: Array[float] = []
	for result in 4:
		var one := RunState.new()
		SaveFile.restore(one, path)
		one.cooking.finish_cooking("main_dish", result)
		one.cooking.eat()
		damage.append(one.cooking.bonus("attack_damage"))
		eggs.append(one.twist("main_dish", "eggs"))
		check(one.cooking.cooked.is_empty() and one.cooking.served == {"main_dish": result}, "eaten")
		SaveFile.store(one, path + "2", true)
		var again := RunState.new()
		SaveFile.restore(again, path + "2")
		check(is_equal_approx(again.cooking.bonus("attack_damage"), damage[-1]), "and saved with the meal")
		one.cooking.clear_meal()
		check(one.cooking.served.is_empty(), "gone with it")
	for i in 4:
		check(is_equal_approx(damage[i], damage[0] * [1.0, 1.05, 1.1, 1.15][i]), "result %d: %s" % [i, damage[i]])
	check(eggs[1] == eggs[0] and eggs[2] == eggs[0] and eggs[3] == eggs[0] + 1, "only Perfect helps forms (%s)" % [eggs])
	c.finish_cooking("main_dish", 3)
	check(c.story("main_dish").any(func(line: Dictionary) -> bool: return line.kind == "cooked" and "Perfect" in line.text), "the hearth says so")
	c.throw_out("main_dish")
	check(c.cooked.is_empty() and c.slotted.is_empty() and c.count("garlic:3") == before, "throwing it out loses it")
	# What is bad about a dish doesn't grow, and what is better smaller does.
	var bad := Recipe.totals({"side/base/0": "lemon:3"} as Dictionary[String, String], [], [] as Array[String], {}, 0, {"side": 3})
	check(bad.side.stats.move_speed == -60.0, "lemon still slows you as much (%s)" % bad.side.stats)
	var quick := Recipe.totals({"dessert/garnish/0": "lemon:3"} as Dictionary[String, String], [], [] as Array[String], {}, 0, {"dessert": 3})
	check(is_equal_approx(quick.dessert.stats.dodge_cooldown, -0.345), "a shorter wait gets shorter (%s)" % quick.dessert.stats)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + "2")
