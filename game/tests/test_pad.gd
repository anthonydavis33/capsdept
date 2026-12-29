extends "res://tests/scene_test.gd"
## Plays with nothing but a controller: fighting, every menu, and switching back to the mouse.

const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Stew := preload("res://scripts/core/stew.gd")
const SAVE := "user://test_pad.json"


func _run() -> void:
	await start_game(SAVE)
	Feel.on = false
	await _test_switching()
	await _test_station()
	await _test_mycelium()
	await _test_web()
	await _test_curing()
	await _test_grindstone()
	await _test_bench()
	await _test_stockpot()
	await _test_pause()
	await _test_walking()
	await _test_fighting()
	await _test_reach()
	await _test_mouse_again()
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SAVE.get_basename() + "_settings.cfg")
	finish("PAD")


func pad(which: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = pressed
	Input.parse_input_event(event)


func pad_tap(which: JoyButton, wait: int = 8) -> void:
	pad(which, true)
	await frames(2)
	pad(which, false)
	await frames(wait)


func axis(which: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = value
	Input.parse_input_event(event)


func stick(tilt: Vector2, right: bool = false) -> void:
	axis(JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, tilt.x)
	axis(JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, tilt.y)


func cursor_of(menu: Control) -> PadCursor:
	return menu.get_children().filter(func(node: Node) -> bool: return node is PadCursor)[0]


## With the d-pad, until the frame is around it.
func go_to(menu: Control, goal: Control, way: JoyButton) -> bool:
	for i in 60:
		if cursor_of(menu).current == goal:
			return true
		await pad_tap(way, 3)
	return false


func _test_switching() -> void:
	main.player.position = main.room.position + main.room.get_node("CookingStation").position + Vector2(0, 45)
	await frames(3)
	check(main.prompt.text.begins_with("E: "), "the keyboard has E (%s)" % main.prompt.text)
	stick(Vector2(0.1, 0.0))
	await frames(2)
	check(not Pad.used, "a drifting stick is nothing")
	await pad_tap(JOY_BUTTON_RIGHT_STICK)
	check(Pad.used and main.prompt.text.begins_with("X: "), "the controller has X (%s)" % main.prompt.text)
	for id: String in Pad.NAMES:
		check("{" not in Pad.words("{%s}" % id), id + " has a name")
	for text: String in [JSON.stringify(Data.opening)]:
		for part in text.split("{").slice(1):
			var id := part.get_slice("}", 0)
			check('"' in id or Pad.NAMES.has(id), "%s is something to press" % id)


func _test_station() -> void:
	await pad_tap(JOY_BUTTON_X)
	var station := main.station
	var cooking := main.run.cooking
	check(station.visible, "X opens the station")
	await shot("pad_station")
	var cursor := cursor_of(station)
	check(cursor.current == station.choice_list.get_child(0), "starts at the first ingredient")
	var first: String = station.selected
	await pad_tap(JOY_BUTTON_A)
	check(cooking.slotted.has(first) and station.selected != first, "A puts it in and goes on")
	check(cursor.current == station.choice_list.get_child(0), "to the first one for the next slot")
	await pad_tap(JOY_BUTTON_LEFT_SHOULDER)
	check(station.selected == first, "LB goes back a slot")
	await pad_tap(JOY_BUTTON_X)
	check(not cooking.slotted.has(first), "X empties it")
	await pad_tap(JOY_BUTTON_DPAD_DOWN)
	check(cursor.current == station.choice_list.get_child(1), "down goes to the next ingredient")
	# Far down a list that is too long to see.
	main._restock()
	root.size = Vector2i(1280, 720)
	station.select("main_dish/spice/0")
	cursor.go_home()
	await frames(6)
	check(station.choice_list.size.y > station.choice_list.get_parent().size.y, "a long list (%s)" % station.choice_list.size.y)
	for i in 60:
		await pad_tap(JOY_BUTTON_DPAD_DOWN, 1)
		if cursor.current == station.eat_button or cursor.current == station.choice_list.get_child(-1):
			break
	await frames(4)
	var seen: Rect2 = station.choice_list.get_parent().get_global_rect().grow(2.0)
	check(cursor.current == station.choice_list.get_child(-1) and seen.encloses(cursor.current.get_global_rect()), "and scrolls along")
	# To a slot by hand.
	await pad_tap(JOY_BUTTON_DPAD_RIGHT)
	check(cursor.current in station.slots.values(), "right goes to the slots")
	var slot: String = cursor.current.slot
	await pad_tap(JOY_BUTTON_A)
	check(station.selected == slot, "A selects a slot")
	# Every slot can be reached, and a whole meal is a row of A's.
	station.select(Data.slots[0])
	for i in Data.slots.size() + 5:
		if not cooking.slotted.has(station.selected) and station.choice_list.get_child_count() > 0:
			cursor.go_home()
			await frames(5)
			await pad_tap(JOY_BUTTON_A)
	var left := Data.slots.filter(func(which: String) -> bool: return not cooking.slotted.has(which) and not cooking.choices(which).is_empty())
	check(cooking.slotted.size() > 8 and left.is_empty(), "A fills all slots (%d, not %s)" % [cooking.slotted.size(), left])
	await shot("pad_full")
	await pad_tap(JOY_BUTTON_Y)
	check(cooking.meal.size() > 3, "Y eats the meal (%d)" % cooking.meal.size())
	await pad_tap(JOY_BUTTON_B)
	check(not station.visible and not paused, "B closes it")
	check(main.player.dodge_wait == 0.0, "without dashing")


func _test_mycelium() -> void:
	main.run.critic_wins = 1
	for level: int in [1, 2, 3]:
		main.run.spores.append(Spore.make(main._rng, level, 1))
	main._show_mycelium(true)
	await frames(8)
	var menu := main.mycelium_menu
	check(cursor_of(menu).current == menu.spore_list.get_child(0), "starts at the first Spore")
	await shot("pad_mycelium")
	await pad_tap(JOY_BUTTON_A)
	check(not main.run.planted.is_empty() and main.run.spores.size() == 2, "A plants it")
	for i in 2:  # past what is planted
		await pad_tap(JOY_BUTTON_DPAD_RIGHT)
	check(cursor_of(menu).current.get_parent() == menu.food_list, "right goes to the food")
	await pad_tap(JOY_BUTTON_A)
	check(main.run.fed.size() == 1, "A feeds it")
	await pad_tap(JOY_BUTTON_B)
	check(not menu.visible, "B closes it")


func _test_bench() -> void:
	var c := main.run.cooking
	c.benches.assign(["main_dish"])
	c.add("garlic:2")
	c.place("garlic:2", "main_dish/spice/0")
	main._show_station(true)
	await frames(8)
	check(await can_reach(main.station, main.station.bench_buttons.main_dish), "the hearth's button for the Grill can be reached")
	main._show_bench("main_dish", true)
	await frames(8)
	await pad_tap(JOY_BUTTON_A)
	check(main.bench_menu.is_real, "A starts it")
	check("Press A" in main.bench_menu._how.text, "and it says what to press (%s)" % main.bench_menu._how.text)
	for i in 400:
		var piece: Dictionary = main.bench_menu.game.next_piece()
		if piece.is_empty() or absf(main.bench_menu.game.time - piece.due[piece.side]) < 0.02:
			break
		await frames(1)
	await pad_tap(JOY_BUTTON_A, 2)
	check(main.bench_menu.game.scores.size() == 1 and main.bench_menu.game.scores[0] > 0.9, "A flips it (%s)" % [main.bench_menu.game.scores])
	await pad_tap(JOY_BUTTON_B)
	check(main.station.visible and not main.bench_menu.visible, "B stops, back to the hearth")
	c.throw_out("main_dish")
	c.benches.clear()
	main._show_station(false)
	await frames(3)


func _test_curing() -> void:
	main.run.boss_level = 5
	main.run.cooking.add("egg:3", 9)
	main.run.spores.assign([{"level": 6, "mods": ["twin"]}])
	main._show_curing(true)
	await frames(8)
	for i in 3:
		await pad_tap(JOY_BUTTON_A)
	check(main.curing_menu.made.ends_with(":heirloom"), "A three times cures the first one (%s)" % main.curing_menu.made)
	await pad_tap(JOY_BUTTON_B)
	check(not main.curing_menu.visible, "B leaves the Curing Table")
	main.run.boss_level = 0
	main.run.cooking.reducing = true
	main.run.cooking.stock.clear()
	main.run.cooking.add("egg:1", 9)
	main._show_station(true)
	main.station.select("main_dish/protein/0")
	await frames(8)
	await pad_tap(JOY_BUTTON_DPAD_RIGHT)
	check(cursor_of(main.station).current == main.station.choice_list.get_child(-1).reduce_button, "right goes to 3 > 1")
	for i in 3:
		await pad_tap(JOY_BUTTON_A)
	check(main.run.cooking.count("egg:2") == 3, "and A cooks down as often as you like (%s)" % main.run.cooking.stock)
	await pad_tap(JOY_BUTTON_B)
	main.run.cooking.reducing = false


func _test_grindstone() -> void:
	var run := main.run
	run.in_dungeon = false
	run.choose_chef("button")
	run.parts.assign(["head/deep_ladle", "handle/long"])
	run.iron = 2
	run.cooking.stock.clear()
	var food: String = Data.ingredients.keys().filter(func(id: String) -> bool: return main.RunState.suits(id, "cold"))[0]
	run.cooking.add(food + ":3", 5)
	var roll: String = Data.spores.rolls.keys().filter(func(id: String) -> bool: return Data.spores.rolls[id].get("kind", "") == "cold")[0]
	run.spores.assign([{"level": 6, "mods": ["twin"], "rolls": {roll: 20}}])
	var menu := main.grindstone_menu
	main._show_grindstone(true)
	await frames(8)
	check(cursor_of(menu).current == menu.lists[0].get_child(0), "starts at the first head")
	for button: Button in menu.lists[1].get_children().slice(0, 5) + [menu.lists[2].get_child(5), menu.close_button]:
		check(button.disabled or await can_reach(menu, button), "the pad gets to " + button.text)
	check(await go_to(menu, menu.lists[0].get_child(2), JOY_BUTTON_DPAD_DOWN), "down to the Deep Ladle")
	await pad_tap(JOY_BUTTON_A)
	check(run.weapon_id("main_dish") == "deep_ladle", "A fits it")
	menu._start_making("cold")
	await frames(8)
	for i in 5:
		await pad_tap(JOY_BUTTON_A)
	check(menu.items.size() == 5, "A picks what it's made of (%s)" % [menu.items])
	await pad_tap(JOY_BUTTON_A)
	check(not menu.spore.is_empty(), "then the Spore")
	await pad_tap(JOY_BUTTON_A)
	check(run.fitted("temper") == "cold", "and makes it")
	menu._start_making("fire")
	await frames(4)
	await pad_tap(JOY_BUTTON_B)
	check(menu.visible and menu.making == "", "B goes back a step")
	await pad_tap(JOY_BUTTON_B)
	check(not menu.visible, "and out")
	run.parts.clear()
	run.builds.clear()
	run.iron = 0
	run.loadout_changed.emit()


func _test_web() -> void:
	main.run.choose_chef("button")
	main.run.deeds = 60
	main._show_web(true)
	await frames(8)
	var menu := main.web_menu
	check(cursor_of(menu).current == menu.knots.encore, "starts where the chef does")
	await pad_tap(JOY_BUTTON_A)
	check(main.run.has_passive("encore"), "A learns it")
	await pad_tap(JOY_BUTTON_DPAD_RIGHT)
	check(cursor_of(menu).current == menu.knots.tempo and menu.shown == "tempo", "right goes on, and tells about it (%s)" % menu.shown)
	await shot("pad_web")
	for id: String in ["one_pot", "flourish", "swat"]:
		check(await can_reach(menu, menu.knots[id]), "the pad gets to " + id)
	await pad_tap(JOY_BUTTON_B)
	check(not menu.visible and not paused, "B closes it")
	main.run.forget_all()


## Whether some way of pressing directions gets there.
func can_reach(menu: Control, goal: Control) -> bool:
	var cursor := cursor_of(menu)
	var ways: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	var seen: Array[Control] = [cursor.current]
	for control: Control in seen:  # grows along the way
		for way in ways:
			cursor.current = control
			cursor.move(way)
			if cursor.current not in seen:
				seen.append(cursor.current)
	cursor.current = seen[0]
	await frames(1)
	return goal in seen


func _test_stockpot() -> void:
	main.run.in_dungeon = true  # or nothing goes in the bag
	main.run.bag = {"pepper:1": 2, "egg:1": 1} as Dictionary[String, int]
	var stew := Stew.new()
	main._show_stockpot(stew)
	await frames(8)
	var menu := main.stockpot_menu
	await pad_tap(JOY_BUTTON_A)
	check(stew.parts.size() == 1, "A puts one in the pot")
	check(await go_to(menu, menu.pot_list.get_child(0), JOY_BUTTON_DPAD_RIGHT), "right goes to the pot")
	await pad_tap(JOY_BUTTON_A)
	check(stew.parts.is_empty() and main.run.bag_size() == 3, "A takes it back")
	check(cursor_of(menu).current.get_parent() == menu.bag_list, "and goes back to the bag")
	await shot("pad_stockpot")
	await pad_tap(JOY_BUTTON_B)
	check(not menu.visible and not paused, "B closes it")
	main.run.bag.clear()
	main.run.in_dungeon = false


func _test_pause() -> void:
	await pad_tap(JOY_BUTTON_START)
	var menu := main.pause_menu
	check(menu.visible and paused, "Menu stops the game")
	check(cursor_of(menu).current == menu.buttons.go_on, "at the first button")
	await shot("pad_pause")
	check(await go_to(menu, menu.buttons.sound, JOY_BUTTON_DPAD_DOWN), "down goes to the sound")
	await pad_tap(JOY_BUTTON_A)
	check(AudioServer.is_bus_mute(0) and "off" in menu.buttons.sound.text, "sound off")
	var kept := ConfigFile.new()
	kept.load(SAVE.get_basename() + "_settings.cfg")
	check(kept.get_value("game", "sound", true) == false, "and it's kept")
	await pad_tap(JOY_BUTTON_A)
	check(not AudioServer.is_bus_mute(0), "and on")
	await pad_tap(JOY_BUTTON_START)
	check(not menu.visible and not paused, "Menu goes on")
	await pad_tap(JOY_BUTTON_START)
	await pad_tap(JOY_BUTTON_A)
	check(not menu.visible and not paused, "so does the first button")
	main._on_pad_connected(Pad.device, false)
	check(menu.visible and paused, "stops when the controller is gone")
	main._show_pause(false)
	await pad_tap(JOY_BUTTON_BACK)
	check(main.big_map.visible, "View opens the map")
	await shot("pad_map")
	await pad_tap(JOY_BUTTON_B)
	check(not main.big_map.visible, "B closes it")


func _test_walking() -> void:
	main.player.global_position = at(-14, 0)
	stick(Vector2.LEFT)
	for i in 200:
		await frames(1)
		if main.run.in_dungeon and not main._between_rooms:
			break
	stick(Vector2.ZERO)
	check(main.run.in_dungeon, "through a door")
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	main.run.extract()
	await frames(3)


func _test_fighting() -> void:
	var player := main.player
	await clear_enemy()
	player.global_position = at(-4, 0)
	stick(Vector2.UP)
	await frames(10)
	check(player.aim_direction.dot(Vector2.UP) > 0.99, "looks where you walk")
	stick(Vector2.UP)
	stick(Vector2.RIGHT, true)
	await frames(5)
	check(player.aim_direction.dot(Vector2.RIGHT) > 0.99 and player.velocity.y < 0.0, "the right stick aims, whatever way you go")
	stick(Vector2.ZERO)
	stick(Vector2.ZERO, true)
	await frames(5)
	check(player.aim_direction.dot(Vector2.RIGHT) > 0.99, "and it stays there")
	player.global_position = at(-4, 0)
	var tomato := still_enemy(at(1, 0.5))  # a bit off to the side
	await frames(3)
	check(player.aim_direction.y > 0.05 and player._goal().distance_to(tomato.global_position + Vector2(0, -12)) < 1.0, "help with the last bit")
	await shot("pad_aim")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await frames(60)
	check(lost(tomato) > 0.0, "RT hits it")
	var shots_after := lost(tomato)
	for value: float in [0.9, 0.7, 0.5, 0.0]:  # letting go
		axis(JOY_AXIS_TRIGGER_RIGHT, value)
	await frames(2)
	check(not player._pressed.has("attack") and not player._held.has("attack"), "letting go stops at once")
	await frames(60)
	check(lost(tomato) - shots_after <= player.run.weapon_damage("main_dish") * 2.5, "no attacks after that")
	tomato.global_position = at(-4, 5)
	await frames(3)
	check(player.aim_direction.dot(Vector2.RIGHT) > 0.99, "no help for what you don't aim at")
	var from := player.global_position
	for which: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		player.dodge_wait = 0.0
		await pad_tap(which, 20)
		check(player.dodge_wait > 0.0, "dashes with button %d" % which)
	check(player.global_position.x > from.x + 60.0, "where you look")
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await frames(4)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(player._secondary_wait > 0.0, "LT is the secondary")
	player.vitals.health = 50.0
	main.run.refill_potions()
	await pad_tap(JOY_BUTTON_Y)
	check(player.vitals.health >= 50.0 and (main.run.potions == 0 or player.vitals.health > 50.0), "Y drinks")


## A bomb lands on the enemy you aim at, not behind it.
func _test_reach() -> void:
	main.run.hold("pepper_bomb")
	var player := main.player
	await clear_enemy()
	player.global_position = at(-4, 0)
	player._secondary_wait = 0.0
	stick(Vector2.RIGHT, true)
	var near := still_enemy(at(-1, 0))
	await frames(4)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await frames(4)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await frames(60)
	check(lost(near) > 0.0, "a bomb lands on it")
	stick(Vector2.ZERO, true)


func _test_mouse_again() -> void:
	await point_at(screen(at(-4, -8)))
	await point_at(screen(at(-4, -5)))
	await frames(3)
	check(not Pad.used, "moving the mouse switches back")
	check(main.player.aim_direction.dot(main.player.global_position.direction_to(at(-4, -5))) > 0.95, "and it aims again")
	await tap(KEY_ESCAPE)
	check(main.pause_menu.visible and "Esc" in main.pause_menu.buttons.go_on.text, "Esc stops the game too")
	await tap(KEY_ESCAPE)
	check(not main.pause_menu.visible and not paused, "and goes on")
