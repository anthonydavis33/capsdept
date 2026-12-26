extends SceneTree
## Plays the real scene with real key and mouse events. Must print GAME OK.
## With "-- --shots=folder" and no --headless it saves screenshots instead. Aiming then follows the
## real mouse, so checks that need aim only count headless.

const Main := preload("res://scripts/game/main.gd")
const Enemy := preload("res://scripts/game/enemy.gd")
const DebugLabel := preload("res://scripts/game/debug_label.gd")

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
	await _test_station()
	await _test_fire_kill()
	await _test_replace_meal()
	await _test_enemy_attack()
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


func button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_final_transform() * mouse
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0 as MouseButtonMask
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
	for card in main.station.stock_list.get_children():
		if card.item == item:
			return card.get_global_rect().get_center()
	check(false, "no card for " + item)
	return Vector2.ZERO


func screen(world: Vector3) -> Vector2:
	return root.get_camera_3d().unproject_position(world)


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


func new_enemy(at: Vector3) -> Enemy:
	await clear_enemy()
	main.room._spawn_enemy()
	main.room.enemy.position = at
	main.room._respawn = 1000.0
	await frames(1)
	return main.room.enemy


## Distance covered in one second while holding D.
func measure_speed() -> float:
	await clear_enemy()
	main.room.player.position = Vector3(-6, 0, 5)
	key(KEY_D, true)
	await frames(5)
	var start := main.room.player.position.x
	await frames(60)
	var moved := main.room.player.position.x - start
	key(KEY_D, false)
	await frames(2)
	return moved


func _test_move_and_aim() -> void:
	check(absf(await measure_speed() - 6.0) < 0.1, "base speed is 6 m/s")
	# Run away from an enemy while shooting back at it.
	main.room.player.position = Vector3(0, 0, 0)
	var enemy := await new_enemy(Vector3(-4, 0, 0))
	key(KEY_D, true)
	await point_at(screen(enemy.global_position + Vector3.UP * 0.9))
	await button(true)
	for i in 50:
		await point_at(screen(enemy.global_position + Vector3.UP * 0.9))
		if i == 25:
			await shot("combat")
	key(KEY_D, false)
	await button(false)
	check(main.room.player.position.x > 4.0, "moved right while shooting left")
	check(main.room.player.aim_direction.x < -0.95, "aimed left")
	check(enemy.vitals.health < 50.0, "shots hit while running away")
	check(fmod(50.0 - enemy.vitals.health, 10.0) == 0.0, "each hit does the player's 10 damage")
	await clear_enemy()


func _test_station() -> void:
	var c := main.run.cooking
	await tap(KEY_C)
	check(main.station.visible and paused, "C opens the station and pauses")
	await drag(card_at(CHOICE), slot_at(MAIN_SLOT))
	check(c.slotted.get(MAIN_SLOT) == CHOICE and c.count(CHOICE) == 2, "drag into a slot")
	check(main.station.stock_list.get_child(1).text == "Pepper  x2", "stock list refreshes")
	await drag(slot_at(MAIN_SLOT), slot_at(SIDE_SLOT))
	check(c.slotted.get(SIDE_SLOT) == CHOICE and c.slotted.size() == 1, "drag to another slot")
	await drag(slot_at(SIDE_SLOT), slot_at("side/base/0"))
	check(c.slotted.get(SIDE_SLOT) == CHOICE and c.count(CHOICE) == 2, "a slot it doesn't fit leaves it where it was")
	await start_drag(slot_at(SIDE_SLOT), slot_at(MAIN_SLOT))
	check(root.gui_is_dragging(), "dragging")
	await shot("station_drag")
	await tap(KEY_C)
	await button(false)
	check(not main.station.visible and not paused, "C closes the station during a drag")
	check(c.slotted.get(SIDE_SLOT) == CHOICE and c.count(CHOICE) == 2, "a cancelled drag changes nothing")
	await tap(KEY_C)
	check(main.station.slots[SIDE_SLOT]._name.text == "Pepper", "the slot still shows it")
	await drag(slot_at(SIDE_SLOT), card_at(CHOICE))
	check(c.slotted.is_empty() and c.count(CHOICE) == 3, "drag back out onto stock")
	await drag(card_at(PRIME), slot_at(SIDE_SLOT))
	await drag(slot_at(SIDE_SLOT), Vector2(1100, 600))
	check(c.slotted.is_empty() and c.count(PRIME) == 3, "drag out onto empty space")
	await drag(card_at(CHOICE), slot_at(MAIN_SLOT))
	await drag(card_at(PRIME), slot_at("main_dish/spice/1"))
	await drag(card_at(PRIME), slot_at("dessert/garnish/0"))
	await shot("station")
	await drag(slot_at("main_dish/spice/1"), Vector2(1100, 600))
	await drag(slot_at("dessert/garnish/0"), Vector2(1100, 600))
	await _eat()
	check(c.meal_effects() == (["fire"] as Array[String]) and c.count(CHOICE) == 2, "ate it with the button")
	await tap(KEY_C)


func _eat() -> void:
	await point_at(main.station.eat_button.get_global_rect().get_center())
	await button(true)
	await button(false)


func _test_fire_kill() -> void:
	main.room.player.position = Vector3(0, 0, 4)
	var enemy := await new_enemy(Vector3(0, 0, -3))
	await point_at(screen(enemy.global_position + Vector3.UP * 0.9))
	await button(true)
	await button(false)
	await frames(30)
	check(enemy.vitals.active_effects() == (["fire"] as Array[String]), "hit sets it on fire")
	var health := enemy.vitals.health
	await frames(35)
	check(enemy.vitals.health < health and enemy.vitals.health >= 28.0, "it burns without more hits")
	if shots != "":
		enemy.take_hit(1.0, ["fire"] as Array[String])
		await frames(12)
	await shot("burning")
	enemy.take_hit(1000.0, [] as Array[String])
	await frames(3)
	check(main.room.enemy == null and not is_instance_valid(enemy), "enemy dies")
	var pickups := main.room.get_children().filter(func(node: Node) -> bool: return node.has_method("setup") and "item" in node)
	check(pickups.size() == 1, "it drops one ingredient")
	if pickups.size() == 1:
		check(pickups[0].debug_text() == "Pepper x1", "pickup text")
		await shot("pickup")
		var before := main.run.cooking.count(CHOICE)
		main.room.player.position = pickups[0].position
		await frames(5)
		check(main.run.cooking.count(CHOICE) == before + 1, "picked up exactly one")
	main.room._respawn = 0.0
	await frames(2)
	check(main.room.enemy != null, "another enemy comes")


func _test_replace_meal() -> void:
	await tap(KEY_C)
	await drag(card_at(PRIME), slot_at(SIDE_SLOT))
	await _eat()
	await tap(KEY_C)
	check(main.run.cooking.meal_effects().is_empty(), "the new meal removes fire")
	check(absf(await measure_speed() - 7.2) < 0.1, "prime pepper really moves the player at 7.2 m/s")


func _test_enemy_attack() -> void:
	var player := main.room.player
	player.position = Vector3.ZERO
	var enemy := await new_enemy(Vector3(0, 0, -6))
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
	check(not DebugLabel.shown and not (player.get_node("DebugLabel") as Label3D).visible, "F1 hides debug text")
	await tap(KEY_F1)
	check(DebugLabel.shown, "F1 shows it again")


func _test_death_keeps_run() -> void:
	var stock := main.run.cooking.stock.duplicate()
	var old_room := main.room
	main.room.player.take_hit(1000.0, [] as Array[String])
	await frames(120)
	check(main.room != old_room and main.room.player.vitals.health == 100.0, "restarts after dying")
	check(not is_instance_valid(old_room), "the old room is gone")
	check(main.run.cooking.stock == stock and main.run.stat("move_speed") == 720.0, "stock and meal survive")
