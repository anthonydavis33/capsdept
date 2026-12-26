extends "res://tests/scene_test.gd"
## Fighting, cooking and every action, in the practice room. Must print GAME OK.

const SAVE := "user://test_game_save.json"
const DebugLabel := preload("res://scripts/game/debug_label.gd")

const Feel := preload("res://scripts/game/feel.gd")
const CHOICE := "pepper:2"
const PRIME := "pepper:3"
const MAIN_SLOT := "main_dish/spice/0"
const SIDE_SLOT := "side/spice/0"


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""  # freezes would upset the timing of the other tests
	main._start_plan(FloorPlan.kitchen(), Vector2i.ZERO)
	await frames(3)
	await _test_move_and_aim()
	await _test_shot_stops_at_wall()
	await _test_station()
	await _test_fire_kill()
	await _test_replace_meal()
	await _test_enemy_attack()
	await _test_crate_in_the_way()
	await _test_onion()
	await _test_blocked_hit()
	await _test_dodge()
	await _test_secondary()
	await _test_primaries()
	await _test_rolling_pin()
	await _test_pot_lid()
	await _test_pepper_bomb()
	await _test_feel()
	await _test_hurt_safety()
	await _test_potion()
	await _test_dessert_dash()
	await _test_dummy()
	await _test_new_reaction()
	await _test_death_keeps_run()
	DirAccess.remove_absolute(SAVE)
	finish("GAME")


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


func clear_enemy() -> void:
	var on := main.room.enemies_on
	main.room.set_enemies(false)
	main.room.enemies_on = on
	main.room._respawn = 1000.0
	await frames(2)


func new_enemy(spot: Vector2, kind: String = "tomato") -> Enemy:
	await clear_enemy()
	var enemy := main.room.spawn_enemy(kind, spot, 1.0)
	await frames(1)
	return enemy


func lost(enemy: Enemy) -> float:
	return enemy.vitals.max_health - enemy.vitals.health


## Distance covered in one second while holding D.
func measure_speed() -> float:
	await clear_enemy()
	main.player.position = at(-6, 3)
	key(KEY_D, true)
	await frames(5)
	var start := main.player.position.x
	await frames(60)
	var moved := main.player.position.x - start
	key(KEY_D, false)
	await frames(2)
	return moved / TILE


func _test_move_and_aim() -> void:
	check(absf(await measure_speed() - 6.0) < 0.1, "base speed is 6 tiles a second")
	# Run away from an enemy while shooting back at it.
	main.player.position = at(0, 0)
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
	check(main.player.position.x > 4.0 * TILE, "moved right while shooting left")
	check(main.player.aim_direction.x < -0.95, "aimed left")
	check(lost(enemy) > 0.0, "shots hit while running away")
	check(fmod(lost(enemy), 10.0) == 0.0, "each hit does the player's 10 damage")
	await clear_enemy()


func _test_shot_stops_at_wall() -> void:
	main.player.position = at(5, 1)  # not level with the door
	await frames(30)
	await point_at(screen(at(7, 1)))
	await button(true)
	await button(false)
	var farthest := 0.0
	for i in 20:
		for node in get_nodes_in_group("shots"):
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
	check(main.player._reload == 0.0, "holding the mouse while closing the station doesn't shoot")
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
	main.player.position = at(0, 3)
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
	check(main.room.enemies.is_empty() and not is_instance_valid(enemy), "enemy dies")
	check(main.run.bag.is_empty() and not main.room.get_children().any(func(node: Node) -> bool: return "item" in node), "practice drops nothing")
	main.room._respawn = 0.0
	await frames(2)
	check(main.room.enemies.size() == 1, "another enemy comes")


func stock_size() -> int:
	var sum := 0
	for item in main.run.cooking.stock:
		sum += main.run.cooking.count(item)
	return sum


func _test_replace_meal() -> void:
	await tap(KEY_C)
	await drag(await card_at(PRIME), slot_at(SIDE_SLOT))
	await _eat()
	await tap(KEY_C)
	check(main.run.cooking.effects("main_dish").is_empty(), "the new meal removes fire")
	check(absf(await measure_speed() - 7.2) < 0.1, "prime pepper really moves the player at 7.2 tiles a second")


func _test_enemy_attack() -> void:
	var player := main.player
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
	var player := main.player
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


func _test_onion() -> void:
	var player := main.player
	player.position = at(0, 3)
	player.vitals.heal(1000.0)
	var onion := await new_enemy(at(0, -3), "onion")
	while onion.state != Enemy.State.WINDUP:
		await frames(1)
	await frames(115)
	check(player.vitals.health == 90.0, "an onion shot hits for 10 (%s)" % player.vitals.health)
	check(onion.position.distance_to(player.position) > 3.0 * TILE, "it keeps its distance")
	while onion.state != Enemy.State.WINDUP:
		await frames(1)
	await frames(40)
	key(KEY_D, true)
	await frames(30)
	await shot("onion")
	key(KEY_D, false)
	await frames(20)
	check(player.vitals.health == 90.0, "walking aside dodges it")


func _test_blocked_hit() -> void:
	await clear_enemy()
	var player := main.player
	player.vitals.heal(1000.0)
	await eat({"dessert/base/0": "egg:2"})
	check(player.blocks == 1, "egg blocks one hit")
	player.take_hit(Hit.new(30.0))
	check(player.vitals.health == player.vitals.max_health and player.blocks == 0, "blocked")
	await frames(35)
	player.take_hit(Hit.new(30.0))
	check(player.vitals.health == player.vitals.max_health - 30.0, "only once")
	player.start_room()
	check(player.blocks == 1, "back in the next room")


func _test_dodge() -> void:
	await clear_enemy()
	var player := main.player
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
	var player := main.player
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


func still_enemy(spot: Vector2) -> Enemy:
	var enemy := main.room.spawn_enemy("tomato", spot, 1.0)
	enemy.asleep = 1000.0
	return enemy


func click(which: MouseButton) -> void:
	await button(true, which)
	await button(false, which)


func _test_primaries() -> void:
	await clear_enemy()
	main.run.cooking.clear_meal()
	var player := main.player
	player.position = at(-2, 0)
	main.run.choose_chef("portobello")
	var near := still_enemy(at(-0.8, 0))
	var far := still_enemy(at(3, 0))
	await frames(30)
	await aim_at(near)
	await button(true)
	check(player.held.texture.resource_path.ends_with("frying_pan.png"), "holds the pan")
	await shot("frying_pan")
	await button(false)
	check(lost(near) == 25.0 and lost(far) == 0.0, "the pan hits hard, but only close by (%s)" % lost(near))
	await clear_enemy()
	main.run.choose_chef("enoki")
	near = still_enemy(at(2, 0))
	await frames(50)
	await aim_at(near)
	await button(true)
	await frames(20)
	await shot("knives")
	await frames(40)
	await button(false)
	await frames(15)
	check(lost(near) >= 20.0 and fmod(lost(near), 5.0) == 0.0, "knives are quick and weak (%s)" % lost(near))
	main.run.choose_chef("button")


func _test_rolling_pin() -> void:
	await clear_enemy()
	var player := main.player
	main.run.hold("rolling_pin")
	player.position = at(-3, 0)
	var enemy := still_enemy(at(-1, 0))
	await frames(60)
	await aim_at(enemy)
	await click(MOUSE_BUTTON_RIGHT)
	await frames(5)
	await shot("rolling_pin")
	await frames(25)
	check(lost(enemy) == 21.0, "a charge hits once (%s)" % lost(enemy))
	check(player.collision_mask == 5, "then enemies block the way again")
	await clear_enemy()
	player.position = at(-3, 0)
	await frames(90)
	await point_at(screen(at(3, 0)))
	await click(MOUSE_BUTTON_RIGHT)
	await frames(30)
	check(absf(player.position.x - at(0.8, 0).x) < 6.0, "it covers 3.8 tiles (%.2f)" % (player.position.x / TILE + 3.0))


func _test_pot_lid() -> void:
	await clear_enemy()
	var player := main.player
	main.run.hold("pot_lid")
	player.position = at(-4, 0)
	var first := still_enemy(at(-2, 0))
	var second := still_enemy(at(0, 0))
	await frames(100)
	await aim_at(second)
	await click(MOUSE_BUTTON_RIGHT)
	var lid: Node2D = player._lid
	await frames(12)
	await shot("pot_lid")
	check(lost(first) == 12.0, "hits on the way out")
	await click(MOUSE_BUTTON_RIGHT)
	check(player._lid == lid, "can't throw another while it's away")
	await frames(70)
	check(lost(first) == 24.0 and lost(second) == 24.0, "and again on the way back (%s, %s)" % [lost(first), lost(second)])
	check(not is_instance_valid(player._lid), "then it's caught")
	await clear_enemy()
	player.position = at(5, 1)
	await frames(30)
	await point_at(screen(at(7, 1)))
	await click(MOUSE_BUTTON_RIGHT)
	await frames(30)
	check(not is_instance_valid(player._lid), "a wall sends it back too")


func _test_pepper_bomb() -> void:
	await clear_enemy()
	var player := main.player
	main.run.hold("pepper_bomb")
	player.position = at(-5, 2)  # a crate is in the way at (-3, 2)
	var first := still_enemy(at(-1, 2))
	var second := still_enemy(at(0, 1))
	var far := still_enemy(at(3, -2))
	await frames(60)
	await point_at(screen(at(-0.6, 1.6)))
	await click(MOUSE_BUTTON_RIGHT)
	await frames(18)
	check(lost(first) == 0.0, "nothing until it lands")
	await shot("bomb_flying")
	await frames(16)
	await shot("bomb")
	check(lost(first) == 30.0 and lost(second) == 30.0 and lost(far) == 0.0, "it blasts a group, over a crate (%s, %s)" % [lost(first), lost(second)])
	await clear_enemy()
	await tap(KEY_F4)
	check(main.run.secondary == "big_ladle" and main.run.unlocked.size() == 2, "F4 tries the next one without unlocking it")


func _test_feel() -> void:
	await clear_enemy()
	Feel.on = true
	var player := main.player
	main.run.choose_chef("enoki")
	player.position = at(-1, 0)
	var enemy := still_enemy(at(0.4, 0))
	await frames(50)
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	await frames(8)
	check(lost(enemy) == 5.0 and main.feel._freeze == 0.0 and main.feel._shake == 0.0, "a knife doesn't freeze or shake")
	check(enemy.position.x > at(0.4, 0).x + 1.0, "but nudges")
	main.run.choose_chef("portobello")
	await frames(20)
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	check(Engine.time_scale < 0.1 and main.feel._shake > 2.0, "the pan does both")
	check(main.feel._numbers.get_children().any(func(node: Node) -> bool: return node is Label and node.text == "25"), "shows the damage")
	await shot("feel_hit")
	await frames(15)
	check(Engine.time_scale == 1.0, "a freeze ends")
	await frames(40)
	check(main.camera.offset == Vector2.ZERO, "and so does shaking")
	enemy.vitals.health = 1.0
	player.position = enemy.position - Vector2(1.2 * TILE, 0)
	await frames(5)
	await aim_at(enemy)
	await click(MOUSE_BUTTON_LEFT)
	check(get_nodes_in_group("effects").size() == 1, "a kill bursts")
	await frames(16)
	await shot("feel_burst")
	await frames(60)
	check(get_nodes_in_group("effects").is_empty(), "and cleans up")
	# Aim must not follow the shaking.
	await point_at(screen(at(5, 0)))
	await frames(3)
	var aim := player.aim_direction
	main.feel._shake = 200.0
	await frames(2)
	check(player.aim_direction.distance_to(aim) < 0.01, "shaking doesn't move your aim")
	main.feel._shake = 0.0
	await tap(KEY_F5)
	check(not Feel.on, "F5 turns it off")
	main.run.choose_chef("button")
	Feel.on = shots != ""


func _test_hurt_safety() -> void:
	await clear_enemy()
	var player := main.player
	player.blocks = 0
	player.vitals.heal(1000.0)
	var full := player.vitals.health
	Feel.on = true
	for i in 3:
		player.take_hit(Hit.new(15.0))
	check(player.vitals.health == full - 15.0, "a group only hits you once")
	check(main.feel._edge > 0.0, "the screen edge turns red")
	await frames(3)
	await shot("feel_hurt")
	Feel.on = shots != ""
	await frames(45)
	player.take_hit(Hit.new(15.0))
	check(player.vitals.health == full - 30.0, "then you can be hurt again")
	await frames(35)
	player.vitals.heal(1000.0)


func _test_potion() -> void:
	await clear_enemy()
	var player := main.player
	await eat({"drink/flavor/0": "chili:2", "drink/enhancement/0": "egg:2"})
	player.vitals.health = 20.0
	check(main.run.potions == 1, "the drink gives a potion")
	await tap(KEY_Q)
	check(player.vitals.health == 65.0 and player.vitals.shield == 15.0, "heals 30 + 15 with a shield")
	check(main.run.attack_effects("appetizer").size() == 2, "and adds its effects to attacks")
	await tap(KEY_Q)
	check(player.vitals.health == 65.0 and main.run.potions == 0, "only one potion")


func _test_dessert_dash() -> void:
	var player := main.player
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
	check(main.room.enemies.is_empty() and not main.room.enemies_on, "F2 removes enemies")
	await eat({MAIN_SLOT: CHOICE, "main_dish/topping/0": "honey:2", "main_dish/spice/1": "chili:2"})
	var player := main.player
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
	check(main.room.enemies.is_empty(), "no enemies while they're off")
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
	main.player.take_hit(Hit.new(1000.0))
	await frames(120)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and main.player.vitals.health == 100.0, "back in the kitchen")
	check(main.run.cooking.stock == stock and main.run.stat("move_speed") == 720.0, "practice costs nothing")
