extends "res://tests/scene_test.gd"
## What each enemy does, and how to beat it, in the practice room. Must print ENEMIES OK.

const SAVE := "user://test_enemies_save.json"
const DebugLabel := preload("res://scripts/game/debug_label.gd")
const Feel := preload("res://scripts/game/feel.gd")


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	main._start_plan(FloorPlan.kitchen(), Vector2i.ZERO)
	await frames(3)
	await _test_roll_hits()
	await _test_roll_misses()
	await _test_dash_through_roll()
	await _test_crowd_at_wall()
	await _test_crate_in_the_way()
	await _test_ring()
	await _test_layers()
	await _test_crab_guard()
	await _test_crab_snap()
	await _test_crab_weapons()
	await _test_pea_pod()
	await _test_peas_hop()
	await _test_garlic()
	await _test_garlic_moves()
	await _test_popcorn_pops()
	await _test_popcorn_as_bomb()
	await _test_practice_turns()
	await _test_debug_text()
	DirAccess.remove_absolute(SAVE)
	finish("ENEMIES")


## Waits until it gets there, or gives up after 8 seconds.
func until(enemy: Enemy, state: Enemy.State) -> void:
	for i in 480:
		if enemy.state == state:
			return
		await frames(1)
	check(false, "never got to %s" % Enemy.State.keys()[state])


func ready_player(spot: Vector2) -> void:
	main.player.position = spot
	main.player.vitals.heal(1000.0)
	await frames(35)


func _test_roll_hits() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 0))
	var tomato := await new_enemy(at(-5, 0))
	await until(tomato, Enemy.State.WINDUP)
	await frames(35)
	await shot("tomato_lane")
	check(player.vitals.health == 100.0, "getting ready doesn't hurt")
	await until(tomato, Enemy.State.ROLL)
	await until(tomato, Enemy.State.CHASE)
	check(player.vitals.health == 80.0, "standing still gets hit once for 20 (%s)" % player.vitals.health)


func _test_roll_misses() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 0))
	var tomato := await new_enemy(at(-5, 0))
	await until(tomato, Enemy.State.WINDUP)
	await frames(30)  # the lane is locked by now
	key(KEY_S, true)
	await frames(18)
	key(KEY_S, false)
	await until(tomato, Enemy.State.DIZZY)
	check(player.vitals.health == 100.0, "stepping out of the lane dodges it")
	check(tomato.position.x > at(12.5, 0).x and tomato.position.x < at(13.5, 0).x, "it only stops at the wall, even at an open door (%.2f)" % (tomato.position.x / TILE))
	await shot("tomato_dizzy")
	tomato.take_hit(Hit.new(10.0))
	check(lost(tomato) == 15.0, "dizzy, it takes half as much again (%s)" % lost(tomato))
	await until(tomato, Enemy.State.CHASE)
	tomato.take_hit(Hit.new(10.0))
	check(lost(tomato) == 25.0, "but not afterwards")


func _test_dash_through_roll() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 0))
	var tomato := await new_enemy(at(-5, 0))
	await until(tomato, Enemy.State.ROLL)
	while tomato.position.x < player.position.x - 1.6 * TILE:
		await frames(1)
	key(KEY_A, true)
	await tap(KEY_SPACE)
	key(KEY_A, false)
	await until(tomato, Enemy.State.DIZZY)
	check(player.vitals.health == 100.0, "a dash goes through it safely")


func _test_crowd_at_wall() -> void:
	var player := main.player
	await clear_enemy()
	player.position = at(-13, 0)
	var crowd: Array[Enemy] = []
	for spot: Vector2 in [Vector2(-12.6, 0), Vector2(-12.8, 0.3), Vector2(-12.8, -0.3), Vector2(-12.6, 0)]:
		crowd.append(still_enemy(at(spot.x, spot.y)))
	await frames(60)
	check(player.position.x > at(-13.2, 0).x, "a crowd can't shove you into a wall (%.2f)" % (player.position.x / TILE))
	check(crowd[0].position.distance_to(crowd[3].position) > 0.5 * TILE, "and enemies spread out")
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	check(player.position.x > at(-12, 0).x, "you can walk out of it")


func _test_crate_in_the_way() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(-3, 3))
	var tomato := await new_enemy(at(-3, 1))  # with a crate between them at (-3, 2)
	tomato._cooldown = 0.0
	await frames(5)
	check(tomato.state == Enemy.State.CHASE and tomato.velocity != Vector2.ZERO, "doesn't roll at a crate")
	await until(tomato, Enemy.State.WINDUP)
	check(tomato._is_way_clear(), "walks around it instead")
	player.position = at(5, -1)
	# Lure it into a crate.
	await clear_enemy()
	await ready_player(at(-5, 2))
	tomato = await new_enemy(at(-4, -1))
	tomato.asleep = 1000.0
	tomato.facing = tomato.position.direction_to(at(-3, 2))
	tomato._direction = tomato.facing
	tomato.asleep = 0.0
	tomato._roll()
	await until(tomato, Enemy.State.DIZZY)
	check(tomato.position.y < at(0, 1.5).y, "a crate stops a roll too")


func _test_ring() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var onion := await new_enemy(at(0, -1), "onion")
	await until(onion, Enemy.State.WINDUP)
	await frames(25)
	await shot("onion_ring_warning")
	await until(onion, Enemy.State.CHASE)
	check(get_nodes_in_group("shots").size() == 8, "a ring of 8 shots")
	await frames(20)
	await shot("onion_ring")
	await frames(50)
	check(player.vitals.health == 90.0, "standing still gets hit for 10 (%s)" % player.vitals.health)
	await ready_player(at(0, 3))
	await until(onion, Enemy.State.WINDUP)
	await until(onion, Enemy.State.CHASE)
	key(KEY_D, true)
	await frames(14)
	key(KEY_D, false)
	await frames(50)
	check(player.vitals.health == 100.0, "standing in a gap doesn't")


func _test_layers() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(-6, 3))
	main._clear_shots()  # from the test before
	var onion := await new_enemy(at(6, -1), "onion")
	onion._cooldown = 100.0
	var speed: float = onion._speed()
	var size: float = onion.sprite.scale.x
	onion.take_hit(Hit.new(30.0))
	check(onion.layers == 3 and onion.state != Enemy.State.WINDUP, "a layer holds 40 damage")
	onion.take_hit(Hit.new(10.0))
	check(onion.layers == 2 and onion.state == Enemy.State.WINDUP, "losing a layer sets it off")
	await frames(10)
	await shot("onion_peel")
	await until(onion, Enemy.State.CHASE)
	check(get_nodes_in_group("shots").size() == 8, "with a ring at once")
	check(onion._speed() > speed and onion.sprite.scale.x < size, "smaller and faster")
	onion.take_hit(Hit.new(1000.0))
	await frames(2)
	check(main.room.enemies.is_empty(), "a big hit goes through every layer")


func hit_from(where: Vector2, damage: float = 10.0) -> Hit:
	var hit := Hit.new(damage, ["fire"])
	hit.from = where
	return hit


func _test_crab_guard() -> void:
	await clear_enemy()
	await ready_player(at(8, 0))
	var crab := await new_enemy(at(-2, 0), "crab")
	crab.asleep = 1000.0
	crab.facing = Vector2.RIGHT
	crab.take_hit(hit_from(at(0, 0)))
	check(lost(crab) == 0.0 and crab.vitals.active_effects().is_empty(), "the claw stops hits from the front, effects too")
	await frames(4)
	await shot("crab_blocked")
	crab.take_hit(hit_from(crab.position + Vector2(20, 60)))
	check(lost(crab) == 0.0, "and a bit to the side")
	crab.take_hit(hit_from(crab.position + Vector2(0, 60).rotated(0.6)))
	check(lost(crab) == 10.0, "but not from behind (%s)" % lost(crab))
	crab.take_hit(Hit.new(10.0))
	check(lost(crab) == 20.0, "nor from above")
	# It takes a while to turn round.
	crab.facing = Vector2.LEFT
	crab.asleep = 0.0
	await frames(30)
	check(absf(crab.facing.angle_to(Vector2.RIGHT)) > 1.5, "turns slowly")
	await frames(90)
	check(absf(crab.facing.angle_to(Vector2.RIGHT)) < 0.3, "but gets there")


func _test_crab_snap() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 0))
	var crab := await new_enemy(at(-2.5, 0), "crab")
	crab.facing = Vector2.RIGHT
	await until(crab, Enemy.State.WINDUP)
	await frames(10)
	await shot("crab_snap")
	check(player.vitals.health == 100.0, "getting ready doesn't hurt")
	await until(crab, Enemy.State.OPEN)
	check(player.vitals.health == 78.0, "standing still gets snapped for 22 (%s)" % player.vitals.health)
	crab.take_hit(hit_from(player.position))
	check(lost(crab) == 10.0, "then the front is open")
	await shot("crab_open")
	await until(crab, Enemy.State.CHASE)
	crab.take_hit(hit_from(crab.position + crab.facing * 40.0))
	check(lost(crab) <= 22.0 and crab.vitals.health > 0.0, "and closed again")
	# Dash through it during the wind-up.
	await ready_player(at(0, 0))
	crab = await new_enemy(at(-2, 0), "crab")
	crab.facing = Vector2.RIGHT
	await until(crab, Enemy.State.WINDUP)
	await frames(15)
	key(KEY_A, true)
	await tap(KEY_SPACE)
	key(KEY_A, false)
	await frames(15)
	check(player.position.x < crab.position.x, "a dash gets behind it")
	await until(crab, Enemy.State.OPEN)
	check(player.vitals.health == 100.0, "and the snap misses")


## With each chef's own weapon, and the lid on its way back.
func _test_crab_weapons() -> void:
	var player := main.player
	for chef: String in ["button", "portobello", "enoki"]:
		main.run.choose_chef(chef)
		for behind: bool in [false, true]:
			await clear_enemy()
			await ready_player(at(-1.5, 3))
			var crab := await new_enemy(at(0, 3), "crab")
			crab.asleep = 1000.0
			crab.facing = Vector2.RIGHT if behind else Vector2.LEFT
			await aim_at(crab)
			await click(MOUSE_BUTTON_LEFT)
			await frames(15)
			check((lost(crab) > 0.0) == behind, "%s from %s (%s)" % [chef, "behind" if behind else "the front", lost(crab)])
	main.run.choose_chef("button")
	main.run.hold("pot_lid")
	await clear_enemy()
	await ready_player(at(-3, 3))
	var target := await new_enemy(at(-1, 3), "crab")
	target.asleep = 1000.0
	target.facing = Vector2.LEFT
	await aim_at(target)
	await click(MOUSE_BUTTON_RIGHT)
	await frames(90)
	check(lost(target) == 12.0, "a lid gets it on the way back (%s)" % lost(target))
	main.run.hold(main.run.home_secondary)


func _test_pea_pod() -> void:
	await clear_enemy()
	await ready_player(at(-8, 3))
	var pod := await new_enemy(at(4, 3), "pea_pod")
	pod._cooldown = 0.0
	await until(pod, Enemy.State.WINDUP)
	await until(pod, Enemy.State.CHASE)
	check(main.room.enemies.size() == 4, "lets out three peas (%d)" % main.room.enemies.size())
	await frames(20)
	await shot("peas")
	pod._cooldown = 0.0
	await until(pod, Enemy.State.WINDUP)
	await until(pod, Enemy.State.CHASE)
	check(main.room.enemies.size() == 7, "then three more")
	pod._cooldown = 0.0
	await frames(60)
	check(main.room.enemies.size() == 7 and pod.state == Enemy.State.CHASE, "but never more than six")
	var pea: Enemy = main.room.enemies.back()
	pea.take_hit(Hit.new(5.0))
	await frames(2)
	check(main.room.enemies.size() == 6 and pod._out == 5, "one weak hit is enough for a pea")
	# Walking up to it makes it back off.
	main.player.vitals.heal(1000.0)
	main.player.position = pod.position - Vector2(3 * TILE, 0)
	var before := pod.position.distance_to(main.player.position)
	await frames(30)
	check(pod.position.distance_to(main.player.position) > before + 0.5 * TILE, "the pod keeps away")
	pod.take_hit(Hit.new(1000.0))
	await frames(2)
	check(main.room.enemies.is_empty(), "its peas go with it")


func _test_peas_hop() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var pea := await new_enemy(at(-3, 3), "pea")
	await until(pea, Enemy.State.WINDUP)
	check(player.vitals.health == 100.0, "a pea shows its hop first")
	await until(pea, Enemy.State.ROLL)
	await until(pea, Enemy.State.CHASE)
	check(player.vitals.health == 94.0, "standing still gets hopped on for 6 (%s)" % player.vitals.health)
	await ready_player(at(0, 3))
	await until(pea, Enemy.State.WINDUP)
	await frames(8)
	key(KEY_S, true)
	await frames(20)
	key(KEY_S, false)
	await until(pea, Enemy.State.CHASE)
	check(player.vitals.health == 100.0, "stepping aside dodges it")


func _test_garlic() -> void:
	await clear_enemy()
	await ready_player(at(-10, 3))
	var garlic := await new_enemy(at(4, 3), "garlic")
	garlic.asleep = 1000.0
	var near := still_enemy(at(5.5, 3))
	var other := main.room.spawn_enemy("garlic", at(4, 4.5), 1.0)
	other.asleep = 1000.0
	near.take_hit(Hit.new(10.0, ["fire"]))
	await frames(40)
	check(lost(near) == 0.0, "nothing hurts an enemy in the smell, nor does burning")
	near.take_hit(Hit.new(10.0))
	await frames(4)
	await shot("garlic")
	other.take_hit(Hit.new(10.0))
	check(lost(other) == 10.0, "garlics don't protect each other")
	near.position = at(9, 3)
	near.take_hit(Hit.new(10.0))
	check(lost(near) >= 10.0, "outside it, hits count")
	near.position = at(5.5, 3)
	await frames(2)
	var health := near.vitals.health
	garlic.take_hit(Hit.new(1000.0))
	other.take_hit(Hit.new(1000.0))
	near.take_hit(Hit.new(10.0))
	check(near.vitals.health <= health - 10.0, "without garlic, nothing protects it")


func _test_garlic_moves() -> void:
	await clear_enemy()
	await ready_player(at(-10, 3))
	var garlic := await new_enemy(at(0, 3), "garlic")
	var friend := still_enemy(at(8, 3))
	await frames(150)
	check(garlic.covers(friend), "follows its friends")
	main.player.position = garlic.position - Vector2(2 * TILE, 0)
	await frames(40)
	check(garlic.position.distance_to(main.player.position) > 3.0 * TILE, "and shies away from you")


func _test_popcorn_pops() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var popcorn := await new_enemy(at(-4, 3), "popcorn")
	await until(popcorn, Enemy.State.WINDUP)
	await frames(35)
	await shot("popcorn_fuse")
	check(player.vitals.health == 100.0, "swelling doesn't hurt")
	await frames(25)
	check(player.vitals.health == 75.0 and main.room.enemies.is_empty(), "standing still costs 25 (%s)" % player.vitals.health)
	await ready_player(at(0, 3))
	popcorn = await new_enemy(at(-4, 3), "popcorn")
	await until(popcorn, Enemy.State.WINDUP)
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	await frames(30)
	check(player.vitals.health == 100.0 and main.room.enemies.is_empty(), "walking away is enough")


func _test_popcorn_as_bomb() -> void:
	await clear_enemy()
	await ready_player(at(-8, 3))
	var popcorn := await new_enemy(at(0, 3), "popcorn")
	popcorn.asleep = 1000.0
	var near := still_enemy(at(3, 3))
	var second := main.room.spawn_enemy("popcorn", at(4.3, 3), 1.0)
	second.asleep = 1000.0
	var hit := Hit.new(1000.0)
	hit.push = Vector2(2.0 * TILE, 0)
	hit.weight = 1.0
	popcorn.take_hit(hit)
	await frames(15)
	check(main.room.enemies.size() == 3 and lost(near) == 0.0, "killing it lights a fuse")
	check(popcorn.position.x > at(1.5, 0).x, "and it can be knocked into others")
	await frames(18)
	await shot("popcorn_pop")
	check(lost(near) == 60.0, "where the pop hurts them (%s)" % lost(near))
	near.position = at(4.3, 4)
	second.take_hit(Hit.new(1000.0))
	second.take_hit(Hit.new(1000.0))
	await frames(33)
	check(main.room.enemies.size() == 1 and lost(near) == 120.0, "one pop each (%s)" % lost(near))


func _test_practice_turns() -> void:
	await clear_enemy()
	await ready_player(at(-10, 3))
	main.room._practice_turn = 0
	var seen: Array[String] = []
	for i in 6:
		await tap(KEY_F6)
		seen.append(main.message.text.trim_prefix("Now fighting: ").trim_suffix("."))
	check(seen == ["Tomato", "Onion", "Crab", "Popcorn", "Pea Pod", "Garlic"], "F6 goes through every kind (%s)" % [seen])
	check(main.room.enemies.size() == 2, "garlic brings someone to protect")
	main.player.vitals.heal(1000.0)


func _test_debug_text() -> void:
	await tap(KEY_F1)
	check(not DebugLabel.shown and not (main.player.get_node("DebugLabel") as CanvasLayer).visible, "F1 hides debug text")
	await tap(KEY_F1)
	check(DebugLabel.shown, "F1 shows it again")
	main.player.vitals.heal(1000.0)
