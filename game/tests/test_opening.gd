extends "res://tests/scene_test.gd"
## A new game: the first night, and the kitchen opening up after it. Must print OPENING OK.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Room := preload("res://scripts/game/room.gd")
const Feel := preload("res://scripts/game/feel.gd")
const KEY_FOR := {Vector2i.LEFT: KEY_A, Vector2i.RIGHT: KEY_D}
var SAVE := "user://test_opening_%d.json" % OS.get_process_id()


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await new_game()
	Feel.on = shots != ""
	await _test_cold_kitchen()
	await _test_giving_up_early()
	await _test_first_rooms()
	await _test_way_out()
	await _test_warm_kitchen()
	await _test_opening_up()
	await _test_skipping()
	_test_old_saves()
	DirAccess.remove_absolute(SAVE)
	finish("OPENING")


func new_game() -> void:
	if main != null:
		main.free()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = SAVE
	root.add_child(main)
	await frames(3)


func places(script: String) -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return node.get_script() != null and node.get_script().resource_path.ends_with(script) and not node.is_queued_for_deletion())


func step() -> Dictionary:
	var steps: Node2D = places("steps.gd")[0]
	return steps.steps[steps.current]


func says(text: String) -> bool:
	return text in step().get("text", "")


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


func beat_all() -> void:
	for i in 200:
		main.player._hurt_safe = 1.0
		for enemy in main.room.enemies.duplicate():
			enemy.take_hit(Hit.new(100000.0))
		await frames(2)
		if main.room.enemies.is_empty():
			return
	check(false, "every enemy can be defeated")


## Ends a run the hard way.
func die() -> void:
	main.player._hurt_safe = 0.0
	main.player._safe_left = 0.0
	main.player.vitals.kill()
	await frames(roundi(Data.balance.restart_seconds * 60) + 10)


func _test_cold_kitchen() -> void:
	check(main.run.nights == 0 and main.run.cooking.stock.is_empty(), "nothing in the pantry")
	check(main.room.info.doors == ([Vector2i.LEFT] as Array[Vector2i]), "only the left door")
	for script: String in ["waiting_chef.gd", "weapon_stand.gd", "guest.gd"]:
		check(places(script).is_empty(), "nobody and nothing there yet: " + script)
	await shot("opening_kitchen")
	await _test_first_steps()
	await frames(40)
	check(says("Enter the dungeon"), "you only have to learn to walk once")
	main.player.position = places("cooking_station.gd")[0].position + Vector2(0, 50)
	await frames(2)
	await tap(KEY_E)
	check(not main.station.visible and "cold" in main.message.text, "the hearth is cold")
	main.player.position = Vector2(0, -240)
	await frames(2)
	await tap(KEY_E)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and "locked" in main.message.text, "the big door is locked")


## Walks for real, from where a new player starts.
func _test_first_steps() -> void:
	var steps: Node2D = places("steps.gd")[0]
	for code: Key in [KEY_W, KEY_A, KEY_S]:
		await tap(code)
	await frames(60)
	check(steps.current == 0, "three keys aren't enough")
	await shot("opening_three_keys")
	await tap(KEY_D)
	await frames(40)
	check(steps.current == 1 and steps.steps[1].arrow == "left", "all four are")
	await shot("opening_enter")
	var spot := main.room.position
	key(KEY_W, true)
	for i in 120:
		await frames(1)
		if main.player.position.y <= spot.y + 2.0:
			break
	key(KEY_W, false)
	key(KEY_A, true)
	for i in 300:
		await frames(1)
		if main.run.in_dungeon:
			break
	key(KEY_A, false)
	check(main.run.in_dungeon, "the arrow is in line with the door")
	await frames(60)
	await beat_all()
	await walk(Vector2i.RIGHT)


func _test_giving_up_early() -> void:
	await walk(Vector2i.LEFT)
	check(main.run.in_dungeon and main.room.enemies.size() == 1, "one tomato")
	await die()
	check(main.run.nights == 0 and main.room.info.kind == FloorPlan.Kind.KITCHEN and "Try again" in main.message.text, "dying early starts it over (%s)" % main.message.text)
	await walk(Vector2i.LEFT)
	check(main.plan.is_first_night and main.room.enemies.size() == 1, "the same first night")
	await frames(20)
	await shot("opening_tomato")
	check(main.room.enemies[0]._damage == 25.0, "that hits hard")
	check(says("Left mouse"), "how to attack first")
	var tomato := main.room.enemies[0]
	tomato.vitals.max_health = 1000.0
	tomato.vitals.health = 1000.0
	tomato.take_hit(Hit.new(1.0))
	await frames(40)
	check(says("step aside"), "then how to dodge")
	tomato.state = tomato.State.DIZZY
	tomato._state_left = 0.2
	await frames(60)
	check(says("dizzy") and not step().has("arrow"), "then when to hit it")
	await beat_all()
	await frames(2)
	check(step().get("arrow") == "left", "then where to go")
	await shot("opening_go_on")
	await walk(Vector2i.RIGHT)
	check(main.run.nights == 0 and main.room.info.kind == FloorPlan.Kind.KITCHEN, "so does walking back")
	await walk(Vector2i.LEFT)
	await beat_all()


func _test_first_rooms() -> void:
	await walk(Vector2i.LEFT)
	var player := main.player
	await frames(60)
	await shot("opening_fire")
	check(main.room.info.cleared and player.vitals.health == player.vitals.max_health, "arriving at the fire is safe")
	check(says("dash") and not step().has("arrow"), "how to dash")
	var fire := main.room.position.x + 7 * TILE
	# Walking through hurts, wherever you try.
	for y: float in [-8.0, 0.0, 8.0]:
		player.vitals.heal(1000.0)
		player.position = Vector2(fire + 60.0, main.room.position.y + y * TILE)
		await frames(40)
		key(KEY_A, true)
		await frames(30)
		key(KEY_A, false)
		check(player.vitals.health < player.vitals.max_health and player.position.x < fire, "walking through at %s hurts (%s)" % [y, player.vitals.health])
	# Dashing doesn't.
	player.vitals.heal(1000.0)
	player.position = Vector2(fire + 50.0, main.room.position.y)
	await frames(80)
	key(KEY_A, true)
	await tap(KEY_SPACE)
	key(KEY_A, false)
	await frames(30)
	check(player.vitals.health == player.vitals.max_health and player.position.x < fire - 24.0, "a dash gets you through (%s, %.0f)" % [player.vitals.health, player.position.x - fire])
	check(says("The ring at your feet"), "then when you can again")
	player.position.x = main.room.position.x - 8 * TILE
	await frames(40)
	check(step().get("arrow") == "left", "then on")
	await shot("opening_past_fire")
	await walk(Vector2i.LEFT)
	check(main.room.enemies.size() == 3, "then a real fight")
	check(says("Right mouse"), "with the other weapon")
	await frames(20)
	await shot("opening_fight")
	await button(true, MOUSE_BUTTON_RIGHT)
	await frames(2)
	await button(false, MOUSE_BUTTON_RIGHT)
	await frames(40)
	check(says("Defeat them"), "used it")
	await beat_all()
	await frames(2)
	check(says("Pick up") and step().get("arrow") == "left", "then the loot")
	await shot("opening_loot")
	var items := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node)
	check(items.any(func(pickup: Node) -> bool: return pickup.item == "pepper:1") and items.any(func(pickup: Node) -> bool: return pickup.item == "egg:1") and items.size() >= 5, "that leaves the first ingredients (%d)" % items.size())
	for pickup: Node2D in items:
		main.player.global_position = pickup.global_position
		await frames(8)
	check(main.run.bag_size() >= 5, "into the bag (%d)" % main.run.bag_size())
	await frames(40)
	check(says("Tab"), "then look inside")
	await tap(KEY_TAB)
	check(main.big_map.visible, "the map opens")
	await tap(KEY_TAB)
	await frames(40)
	check(says("open door"), "and on")


func _test_way_out() -> void:
	await walk(Vector2i.LEFT)
	check(main.room.info.kind == FloorPlan.Kind.SAFE and places("stockpot.gd").is_empty(), "a safe room")
	await frames(10)
	await shot("opening_safe")
	check(main.plan.has_found_way_out(), "found the way out")
	check(step().get("arrow") == "hatch", "shows the way out")
	main.player.position = main.room.position
	await frames(40)
	check(says("go home") and step().get("arrow") == "left", "and that you can choose")
	await shot("opening_choice")
	await walk(Vector2i.LEFT)
	check(main.room.enemies.size() == 1 and "Beetrice" in main.message.text, "and somebody big behind it")
	await frames(60)
	await shot("opening_miniboss")
	check(says("sprouts"), "what her sprouts do")
	for i in 600:
		main.player._hurt_safe = 1.0
		await frames(1)
		if main.room.enemies.size() > 1:
			break
	check(main.room.enemies.size() > 1, "she plants some")
	await frames(3)
	var beetrice: Node2D = main.room.enemies.filter(func(enemy: Node2D) -> bool: return "sprouts" in enemy)[0]
	for enemy in main.room.enemies.duplicate():
		if enemy != beetrice:
			enemy.take_hit(Hit.new(100000.0))
	main.player._hurt_safe = 1.0
	await frames(40)
	check(says("roots"), "then her roots")
	await shot("opening_roots")
	var bag := main.run.bag_size()
	await die()
	check(main.run.nights == 1 and not main.run.in_dungeon, "the first night is over (%s)" % main.message.text)
	var size := 0
	for item in main.run.cooking.stock:
		size += main.run.cooking.stock[item]
	check(size == ceili(bag / 2.0) + Data.opening.shelf.size(), "half the bag, and something on the shelf (%d)" % size)


func _test_warm_kitchen() -> void:
	check("hearth is lit" in main.message.text and main.room.modulate == Color.WHITE, "the hearth is lit")
	await frames(20)
	await shot("opening_hearth")
	check(Vector2i.RIGHT in main.room.info.doors and not main.plan.is_first_night and main.plan.dungeon_cells().size() == 18, "practice and the real dungeon are open")
	check(places("waiting_chef.gd").is_empty(), "no chefs yet")
	main.player.position = places("cooking_station.gd")[0].position + Vector2(0, 50)
	await frames(2)
	await tap(KEY_E)
	check(main.station.visible, "now you can cook")
	await tap(KEY_E)
	await eat({"main_dish/spice/0": "pepper:1"})
	check(not main.run.cooking.known.is_empty(), "the first dish")
	var again := RunState.new()
	check(SaveFile.restore(again, SAVE) and again.nights == 1 and again.cooking.stock == main.run.cooking.stock, "and it's saved")


func _test_opening_up() -> void:
	await walk(Vector2i.LEFT)
	check(main.room.enemies.size() >= 3, "a real room (%d)" % main.room.enemies.size())
	await die()
	check(main.run.nights == 2 and places("waiting_chef.gd").size() == 3 and places("weapon_stand.gd").size() == 4 and places("guest.gd").size() == 6, "then the others come in")
	check("chefs" in main.message.text, "and you're told (%s)" % main.message.text)
	await frames(20)
	await shot("opening_lively")
	main.player.position = Vector2(0, -240)
	await frames(2)
	check("knock" in main.prompt.text, "the big door is still locked")
	await walk(Vector2i.LEFT)
	await die()
	check(main.run.nights == 3 and "big door" in main.message.text, "until the third night")
	main.player.position = Vector2(0, -240)
	await frames(2)
	check("Critic" in main.prompt.text, "then he's in")


func _test_skipping() -> void:
	DirAccess.remove_absolute(SAVE)
	await new_game()
	check(main.run.nights == 0, "a new game again")
	await tap(KEY_SPACE)
	await tap(KEY_ENTER)
	check(main.run.nights == 0 and "again" in main.message.text, "asks first")
	await tap(KEY_ENTER)
	check(main.run.is_open("boss_door") and places("waiting_chef.gd").size() == 3 and Vector2i.RIGHT in main.room.info.doors, "everything is open")
	check(main.run.cooking.stock.size() == Data.pantry().size() and main.run.cooking.stock.values().all(func(count: int) -> bool: return count == 1), "with one of each")
	var nights := main.run.nights
	await tap(KEY_ENTER)
	check(main.run.nights == nights, "and Enter does nothing more")
	await new_game()
	check(main.run.is_open("boss_door"), "it stays that way")


## From before there was a first night.
func _test_old_saves() -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string('{"version": 1, "stock": {"egg:2": 2}}')
	file.close()
	var run := RunState.new()
	check(SaveFile.restore(run, SAVE) and run.is_open("boss_door"), "an old save has everything open")
