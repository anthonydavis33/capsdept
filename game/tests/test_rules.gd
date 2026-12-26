extends SceneTree
## Stock, slot, meal and health rules. Must print RULES OK.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const RunState := preload("res://scripts/core/run_state.gd")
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
	_test_data()
	_test_slots()
	_test_nothing_lost()
	_test_meals()
	_test_vitals()
	print("RULES OK" if failures == 0 else "RULES FAILED: %d" % failures)
	quit(mini(failures, 1))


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


func _test_meals() -> void:
	var run := RunState.new()
	var c := run.cooking
	check(not c.eat(), "can't eat nothing")
	c.place(PRIME, SIDE)
	check(run.stat("move_speed") == 600.0, "no effect before eating")
	c.eat()
	check(run.stat("move_speed") == 720.0 and c.slotted.is_empty(), "prime side")
	check(c.count(PRIME) == 2, "eating uses it up")
	check(not c.eat() and run.stat("move_speed") == 720.0, "empty meal keeps the old one")
	c.place(TABLE, SIDE)
	c.eat()
	check(run.stat("move_speed") == 660.0, "table side replaces, not stacks")
	c.place(CHOICE, SIDE)
	c.place(PRIME, SIDE_2)
	c.eat()
	check(run.stat("move_speed") == 810.0, "two in one meal add up")
	check(c.meal_effects().is_empty(), "side gives no fire")
	c.place(CHOICE, MAIN)
	c.place(TABLE, MAIN_2)
	check(c.slot_hint(MAIN) == "Hits burn" and c.slot_hint(MAIN_2) == "Adds nothing", "slot hints")
	c.eat()
	check(c.meal_effects() == (["fire"] as Array[String]), "main gives fire once")
	check(run.stat("move_speed") == 600.0, "old speed is gone")
	check(run.stat("attack_damage") == 10.0, "fire doesn't change damage")
	c.add(CHOICE)
	c.place(CHOICE, "drink/flavor/0")
	check(c.slot_hint("drink/flavor/0") == "No effect yet", "drink hint")
	c.eat()
	check(c.meal_effects().is_empty(), "fire is gone after the next meal")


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
	v.damage(100.0)
	v.damage(5.0)
	v.tick(5.0)
	check(v.health == 0.0 and deaths[0] == 1, "dies once")
