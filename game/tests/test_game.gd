extends SceneTree
## Plays the real scene with real key and mouse events. Must print GAME OK.
## With "-- --shots=folder" and no --headless it saves screenshots instead. Aiming then follows the
## real mouse, so checks that need aim only count headless.

const Main := preload("res://scripts/game/main.gd")
const Enemy := preload("res://scripts/game/enemy.gd")
const Hit := preload("res://scripts/core/hit.gd")
const DebugLabel := preload("res://scripts/game/debug_label.gd")

const TILE := 16.0

const CHOICE := "pepper:2"
const PRIME := "pepper:3"
const MAIN_SLOT := "main_dish/spice/0"
const SIDE_SLOT := "side/spice/0"

var failures := 0
var shots := ""
var mouse := Vector2.ZERO
var main: Main


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			shots = argument.trim_prefix("--shots=")
	_run()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(3)
	await _test_move_and_aim()
	await _test_shot_stops_at_wall()
	await _test_station()
	await _test_fire_kill()
	await _test_replace_meal()
	await _test_enemy_attack()
	await _test_crate_in_the_way()
	await _test_dodge()
	await _test_secondary()
	await _test_potion()
	await _test_dessert_dash()
	await _test_dummy()
	await _test_new_reaction()
	await _test_death_keeps_run()
	if shots != "":
		print("SHOTS SAVED")
		quit()
		return
	print("GAME OK" if failures == 0 else "GAME FAILED: %d" % failures)
	quit(mini(failures, 1))


func check(passed: bool, what: String) -> void:
	if not passed and shots == "":
		failures += 1
		printerr("FAIL: ", what)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)


func point_at(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * position
	event.global_position = event.position
	event.relative = position - mouse
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0 as MouseButtonMask
	mouse = position
	Input.parse_input_event(event)
	await frames(1)


func button(pressed: bool, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_final_transform() * mouse
	event.global_position = event.position
	event.button_index = which
	event.button_mask = (1 << (which - 1)) as MouseButtonMask if pressed else 0 as MouseButtonMask
	event.pressed = pressed
	Input.parse_input_event(event)
	await frames(1)


func start_drag(from: Vector2, to: Vector2) -> void:
	await point_at(from)
	await button(true)
	await point_at(from + Vector2(15, 0))
	await point_at(from.lerp(to, 0.5))
	await point_at(to)


func drag(from: Vector2, to: Vector2) -> void:
	await start_drag(from, to)
	await button(false)


func slot_at(slot: String) -> Vector2:
	return main.station.slots[slot].get_global_rect().get_center()


func card_at(item: String) -> Vector2:
	for card: Control in main.station.stock_list.get_children():
		if card.item == item:
			(main.station.stock_list.get_parent() as ScrollContainer).ensure_control_visible(card)
			await frames(2)
			return card.get_global_rect().get_center()
	check(false, "no card for " + item)
	return Vector2.ZERO


func screen(world: Vector2) -> Vector2:
	return root.get_canvas_transform() * world


## A spot in the room, in tiles from the middle.
func at(x: float, y: float) -> Vector2:
	return Vector2(x, y) * TILE


func shot(file: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(file + ".png"))


func clear_enemy() -> void:
	if main.room.enemy != null:
		main.room.enemy.queue_free()
		main.room.enemy = null
	main.room._respawn = 1000.0
	await frames(2)


func new_enemy(spot: Vector2) -> Enemy:
	await clear_enemy()
	main.room._spawn_enemy()
	main.room.enemy.position = spot
	main.room._respawn = 1000.0
	await frames(1)
	return main.room.enemy


func lost(enemy: Enemy) -> float:
	return enemy.vitals.max_health - enemy.vitals.health


## Distance covered in one second while holding D.
func measure_speed() -> float:
	await clear_enemy()
	main.room.player.position = at(-6, 3)
	key(KEY_D, true)
	await frames(5)
	var start := main.room.player.position.x
	await frames(60)
	var moved := main.room.player.position.x - start
	key(KEY_D, false)
	await frames(2)
	return moved / TILE


func _test_move_and_aim() -> void:
	check(absf(await measure_speed() - 6.0) < 0.1, "base speed is 6 tiles a second")
	# Run away from an enemy while shooting back at it.
	main.room.player.position = at(0, 0)
	var enemy := await new_enemy(at(-4, 0))
	key(KEY_D, true)
	await point_at(screen(enemy.global_position))
	await button(true)
	for i in 50:
		await point_at(screen(enemy.global_position))
		if i == 25:
			await shot("combat")
	key(KEY_D, false)
	await button(false)
	check(main.room.player.position.x > 4.0 * TILE, "moved right while shooting left")
	check(main.room.player.aim_direction.x < -0.95, "aimed left")
	check(lost(enemy) > 0.0, "shots hit while running away")
	check(fmod(lost(enemy), 10.0) == 0.0, "each hit does the player's 10 damage")
	await clear_enemy()


func _test_shot_stops_at_wall() -> void:
	main.room.player.position = at(5, 0)
	await frames(30)
	await point_at(screen(at(7, 0)))
	await button(true)
	await button(false)
	var farthest := 0.0
	for i in 20:
		for node in main.room.get_children():
			if node.scene_file_path.ends_with("shot.tscn"):
				farthest = maxf(farthest, node.position.x)
		await frames(1)
	await frames(10)
	check(farthest > 5.0 * TILE and farthest < 6.6 * TILE, "a shot stops at the wall (%.2f)" % (farthest / TILE))


func _test_station() -> void:
	var c := main.run.cooking
	c.add(PRIME, 3)
	await tap(KEY_C)
	check(main.station.visible and paused, "C opens the station and pauses")
	await drag(await card_at(CHOICE), slot_at(MAIN_SLOT))
	check(c.slotted.get(MAIN_SLOT) == CHOICE and c.count(CHOICE) == 3, "drag into a slot")
	check(main.station.stock_list.get_child(0).text == "Pepper  x3", "stock list refreshes")
	await drag(slot_at(MAIN_SLOT), slot_at(SIDE_SLOT))
	check(c.slotted.get(SIDE_SLOT) == CHOICE and c.slotted.size() == 1, "drag to another slot")
	await drag(slot_at(SIDE_SLOT), slot_at("side/base/0"))
	check(c.slotted.get(SIDE_SLOT) == CHOICE and c.count(CHOICE) == 3, "a slot it doesn't fit leaves it where it was")
	await start_drag(slot_at(SIDE_SLOT), slot_at(MAIN_SLOT))
	check(root.gui_is_dragging(), "dragging")
	await shot("station_drag")
	await tap(KEY_C)
	check(main.room.player._reload == 0.0, "holding the mouse while closing the station doesn't shoot")
	await button(false)
	check(not main.station.visible and not paused, "C closes the station during a drag")
	check(c.slotted.get(SIDE_SLOT) == CHOICE and c.count(CHOICE) == 3, "a cancelled drag changes nothing")
	await tap(KEY_C)
	check(main.station.slots[SIDE_SLOT]._name.text == "Pepper", "the slot still shows it")
	await drag(slot_at(SIDE_SLOT), await card_at(CHOICE))
	check(c.slotted.is_empty() and c.count(CHOICE) == 4, "drag back out onto stock")
	await drag(await card_at(PRIME), slot_at(SIDE_SLOT))
	await drag(slot_at(SIDE_SLOT), Vector2(1100, 600))
	check(c.slotted.is_empty() and c.count(PRIME) == 3, "drag out onto empty space")
	await drag(await card_at(CHOICE), slot_at(MAIN_SLOT))
	await drag(await card_at(PRIME), slot_at("main_dish/spice/1"))
	await drag(await card_at(PRIME), slot_at("dessert/garnish/0"))
	await shot("station")
	await drag(slot_at("main_dish/spice/1"), Vector2(1100, 600))
	await drag(slot_at("dessert/garnish/0"), Vector2(1100, 600))
	await _eat()
	check(c.effects("main_dish") == (["fire"] as Array[String]) and c.count(CHOICE) == 3, "ate it with the button")
	await tap(KEY_C)


func _eat() -> void:
	await point_at(main.station.eat_button.get_global_rect().get_center())
	await button(true)
	await button(false)


func _test_fire_kill() -> void:
	main.room.player.position = at(0, 3)
	var enemy := await new_enemy(at(0, -3))
	await point_at(screen(enemy.global_position))
	await button(true)
	await button(false)
	await frames(30)
	check(enemy.vitals.active_effects() == (["fire"] as Array[String]), "hit sets it on fire")
	var health := enemy.vitals.health
	await frames(35)
	check(enemy.vitals.health < health and lost(enemy) <= 22.0, "it burns without more hits")
	if shots != "":
		enemy.take_hit(Hit.new(1.0, ["fire"]))
		await frames(12)
	await shot("burning")
	enemy.take_hit(Hit.new(1000.0))
	await frames(3)
	check(main.room.enemy == null and not is_instance_valid(enemy), "enemy dies")
	var pickups := main.room.get_children().filter(func(node: Node) -> bool: return node.has_method("setup") and "item" in node)
	check(pickups.size() in [1, 2], "it drops one or two ingredients")
	await shot("pickup")
	var before := stock_size()
	for pickup in pickups:
		main.room.player.position = pickup.position
		await frames(5)
	check(stock_size() == before + pickups.size(), "picked up exactly what dropped")
	main.room._respawn = 0.0
	await frames(2)
	check(main.room.enemy != null, "another enemy comes")


func stock_size() -> int:
	var sum := 0
	for item in main.run.cooking.stock:
		sum += main.run.cooking.count(item)
	return sum


## Cooks straight through the rules, for tests that aren't about the station.
func eat(contents: Dictionary) -> void:
	for slot: String in contents:
		main.run.cooking.add(contents[slot])
		check(main.run.cooking.place(contents[slot], slot), "%s in %s" % [contents[slot], slot])
	main.run.cooking.eat()
	await frames(1)


func aim_at(target: Node2D) -> void:
	await point_at(screen(target.global_position))


func _test_replace_meal() -> void:
	await tap(KEY_C)
	await drag(await card_at(PRIME), slot_at(SIDE_SLOT))
	await _eat()
	await tap(KEY_C)
	check(main.run.cooking.effects("main_dish").is_empty(), "the new meal removes fire")
	check(absf(await measure_speed() - 7.2) < 0.1, "prime pepper really moves the player at 7.2 tiles a second")


func _test_enemy_attack() -> void:
	var player := main.room.player
	player.position = Vector2.ZERO
	var enemy := await new_enemy(at(0, -3))
	var closest := 100.0
	while enemy.state != Enemy.State.WINDUP and closest > 0.0:
		await frames(1)
		closest = minf(closest, enemy.position.distance_to(player.position))
		if Engine.get_physics_frames() > 100000:
			break
	check(player.vitals.health == 100.0, "being in range doesn't hurt")
	await frames(10)
	await shot("windup")
	check(player.vitals.health == 100.0, "the wind-up doesn't hurt")
	await frames(30)
	check(player.vitals.health == 85.0, "standing still gets hit once for 15")
	while enemy.state != Enemy.State.WINDUP:
		await frames(1)
	key(KEY_S, true)
	await frames(40)
	key(KEY_S, false)
	check(player.vitals.health == 85.0, "stepping away dodges the swing")
	await tap(KEY_F1)
	check(not DebugLabel.shown and not (player.get_node("DebugLabel") as CanvasLayer).visible, "F1 hides debug text")
	await tap(KEY_F1)
	check(DebugLabel.shown, "F1 shows it again")


func _test_crate_in_the_way() -> void:
	var player := main.room.player
	player.position = at(-3, 3)
	var enemy := await new_enemy(at(-3, 1))  # with a crate between them at (-3, 2)
	var health := player.vitals.health
	await frames(5)
	check(enemy.state == Enemy.State.CHASE and enemy.velocity != Vector2.ZERO, "doesn't swing through a crate")
	for i in 120:
		await frames(1)
		if enemy.state == Enemy.State.WINDUP:
			break
	check(enemy.state == Enemy.State.WINDUP and enemy._is_way_clear(), "walks around it instead")
	await frames(40)
	check(player.vitals.health == health - 15.0, "and can then hit")


func _test_dodge() -> void:
	await clear_enemy()
	var player := main.room.player
	player.vitals.heal(1000.0)
	await eat({SIDE_SLOT: PRIME})
	player.position = at(-5, 3)
	await frames(70)
	key(KEY_D, true)
	await frames(1)
	key(KEY_SPACE, true)
	await frames(2)
	var start := player.position.x
	player.take_hit(Hit.new(50.0))
	check(player.vitals.health == 100.0, "safe at the start of a dash")
	await frames(10)
	key(KEY_SPACE, false)
	check(player.position.x - start > 2.2 * TILE, "a dash covers about 3 tiles (%.2f)" % ((player.position.x - start) / TILE))
	check(player.dodge_wait > 0.5, "then it has to recharge")
	key(KEY_D, false)
	await frames(20)
	player.take_hit(Hit.new(10.0))
	check(player.vitals.health == 90.0, "not safe afterwards")
	var here := player.position
	await tap(KEY_SPACE)
	await frames(5)
	check(player.position.distance_to(here) < 0.01, "can't dash again yet")
	player.position = at(5, 3)
	await frames(60)
	key(KEY_D, true)
	await tap(KEY_SPACE)
	await frames(15)
	key(KEY_D, false)
	check(player.position.x < 6.3 * TILE, "can't dash through walls")


func _test_secondary() -> void:
	var player := main.room.player
	player.position = at(0, 2)
	await eat({"appetizer/spice/0": CHOICE})
	var enemy := await new_enemy(at(0, 0.2))
	await aim_at(enemy)
	await button(true, MOUSE_BUTTON_RIGHT)
	await button(false, MOUSE_BUTTON_RIGHT)
	await shot("swing")
	check(lost(enemy) == 18.0, "swing does 15 + 3 (%s)" % lost(enemy))
	await frames(8)
	check(enemy.position.y < -1.5 * TILE, "and pushes the enemy away")
	await frames(60)
	enemy.position = at(0, 3)
	await point_at(screen(at(0, -3)))
	await button(true, MOUSE_BUTTON_RIGHT)
	check(player._swing_shown > 0.0, "swung again")
	await button(false, MOUSE_BUTTON_RIGHT)
	check(lost(enemy) == 18.0, "a swing can miss")


func _test_potion() -> void:
	await clear_enemy()
	var player := main.room.player
	await eat({"drink/flavor/0": "chili:2", "drink/enhancement/0": "egg:2"})
	player.vitals.health = 20.0
	check(main.run.potions == 1, "the drink gives a potion")
	await tap(KEY_Q)
	check(player.vitals.health == 65.0 and player.vitals.shield == 15.0, "heals 30 + 15 with a shield")
	check(main.run.attack_effects("appetizer").size() == 2, "and adds its effects to attacks")
	await tap(KEY_Q)
	check(player.vitals.health == 65.0 and main.run.potions == 0, "only one potion")


func _test_dessert_dash() -> void:
	var player := main.room.player
	await eat({"dessert/base/0": "lemon:2", "dessert/garnish/0": "vinegar:2"})
	check("pickle" in main.run.cooking.known_reactions, "pickle in dessert")
	player.position = at(-1.5, 0)
	var enemy := await new_enemy(at(0, 0))
	await frames(65)
	player.position = enemy.position - at(1.5, 0)
	key(KEY_D, true)
	await tap(KEY_SPACE)
	await frames(10)
	key(KEY_D, false)
	check(player.position.x > enemy.position.x, "the dash goes through the enemy")
	check(enemy.vitals.stacks("poison") == 1, "and poisons it once")


func _test_dummy() -> void:
	await tap(KEY_F2)
	check(main.room.enemy == null and not main.enemies_on, "F2 removes enemies")
	await eat({MAIN_SLOT: CHOICE, "main_dish/topping/0": "honey:2", "main_dish/spice/1": "chili:2"})
	var player := main.room.player
	var dummy := main.room.get_node("Dummy")
	player.position = dummy.position + at(-4, 0)
	player.vitals.health = 50.0
	await frames(2)
	await aim_at(dummy)
	await button(true)
	await frames(90)
	await button(false)
	await shot("dummy")
	check(dummy.total >= 39.0 and "per second" in dummy.debug_text(), "dummy counts damage (%s)" % dummy.total)
	check(player.vitals.health > 53.0, "honey heals from hits")
	check(is_instance_valid(dummy) and dummy.position == at(5, -3), "dummy stays put")
	await frames(400)
	var before: float = dummy.total
	dummy.take_hit(Hit.new(5.0))
	check(before > 5.0 and dummy.total == 5.0, "count restarts after a pause")
	check(main.room.enemy == null, "no enemies while they're off")
	var size := stock_size()
	await tap(KEY_F3)
	check(stock_size() == size + 30, "F3 adds one of everything")


func _test_new_reaction() -> void:
	await tap(KEY_C)
	await drag(await card_at("egg:2"), slot_at("main_dish/protein/0"))
	await drag(await card_at("chili:2"), slot_at(MAIN_SLOT))
	await drag(await card_at("salt:3"), slot_at("main_dish/spice/1"))
	await drag(await card_at("vinegar:3"), slot_at("drink/liquid/0"))
	check(main.station.slots["main_dish/protein/0"]._hint.text == "???", "unknown shows ???")
	await shot("station")
	await _eat()
	check("Maillard" in main.station._news.text, "a new reaction is announced")
	await drag(await card_at("egg:2"), slot_at("main_dish/protein/0"))
	await drag(await card_at("chili:2"), slot_at(MAIN_SLOT))
	await drag(await card_at("garlic:3"), slot_at("main_dish/extra/0"))
	check(main.station.slots["main_dish/protein/0"]._hint.text != "???", "known after eating")
	await shot("station_known")
	main.run.cooking.eat()
	await eat({SIDE_SLOT: PRIME})
	await tap(KEY_C)


func _test_death_keeps_run() -> void:
	var stock := main.run.cooking.stock.duplicate()
	var old_room := main.room
	main.room.player.take_hit(Hit.new(1000.0))
	await frames(120)
	check(main.room != old_room and main.room.player.vitals.health == 100.0, "restarts after dying")
	check(not is_instance_valid(old_room), "the old room is gone")
	check(main.run.cooking.stock == stock and main.run.stat("move_speed") == 720.0, "stock and meal survive")
