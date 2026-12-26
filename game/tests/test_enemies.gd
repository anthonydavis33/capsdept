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


func _test_debug_text() -> void:
	await tap(KEY_F1)
	check(not DebugLabel.shown and not (main.player.get_node("DebugLabel") as CanvasLayer).visible, "F1 hides debug text")
	await tap(KEY_F1)
	check(DebugLabel.shown, "F1 shows it again")
	main.player.vitals.heal(1000.0)
