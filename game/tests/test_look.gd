extends "res://tests/scene_test.gd"
## The look test room: ledges, stairs and the way home. Needs `-- --look`. Must print LOOK OK.

const LookTest := preload("res://scripts/game/look_test.gd")
const Shot := preload("res://scripts/game/shot.gd")


func _run() -> void:
	if not LookTest.wanted():
		check(false, "start with -- --look")
		finish("LOOK")
		return
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(40)
	check(main.save_path == LookTest.SAVE, "never touches the real save")
	await shot("lk_room")
	await _test_ledge()
	await _test_enemies()
	await _test_way_home()
	DirAccess.remove_absolute(LookTest.SAVE)
	finish("LOOK")


func spot(x: float, y: float) -> Vector2:
	return main.room.position + Vector2(x, y) * TILE


func where() -> Vector2:
	return (main.player.global_position - main.room.position) / TILE


func hold(code: Key, count: int) -> void:
	key(code, true)
	await frames(count)
	key(code, false)


func _test_ledge() -> void:
	var player := main.player
	player.position = spot(-12, 1)
	await hold(KEY_W, 40)
	check(where().y > -0.7, "can't walk up the ledge (%s)" % where())
	key(KEY_W, true)
	await tap(KEY_SPACE)
	await frames(30)
	key(KEY_W, false)
	check(where().y > -0.7, "can't dash up it (%s)" % where())
	player.position = spot(-6, 1)
	await hold(KEY_W, 40)
	check(where().y < -2.6, "the stairs go up (%s)" % where())
	await shot("lk_high")
	player.position = spot(-12, -4)
	await hold(KEY_S, 40)
	check(where().y < -2.4, "can't walk off (%s)" % where())
	await frames(60)
	key(KEY_S, true)
	await tap(KEY_SPACE)
	await frames(25)
	key(KEY_S, false)
	check(where().y > -0.6, "dashing gets you down (%s)" % where())
	for from: Vector2 in [Vector2(-3.4, -4.0), Vector2(-3.4, -2.8), Vector2(-14, -2.8)]:
		for way: Key in [KEY_D, KEY_S]:
			player.position = spot(from.x, from.y)
			await frames(70)
			key(way, true)
			await tap(KEY_SPACE)
			await frames(30)
			key(way, false)
			check(not main.room.is_rim(player.global_position) and player._dash_left == 0.0, "never ends up on the edge (%s, %s, %s)" % [from, way, where()])
	player.position = spot(-10, -4)
	await frames(2)
	await point_at(screen(spot(-10, 4)))
	await button(true)
	var over := false
	for i in 60:
		await frames(1)
		over = over or get_nodes_in_group("shots").any(func(one: Node2D) -> bool: return one.global_position.y > main.room.position.y + 8.0)
	await button(false)
	check(over, "shots fly over the edge")


func _test_enemies() -> void:
	var player := main.player
	player.position = spot(-12, 2)
	await frames(2)
	var tomato := main.room.spawn_enemy("dough", Vector2(-12, -5) * TILE, 1.0)
	var used := false
	for i in 900:
		player._hurt_safe = 1.0
		await frames(1)
		var at := (tomato.global_position - main.room.position) / TILE
		used = used or (at.y > -2.4 and at.y < -0.6 and absf(at.x + 6.0) < 2.0)
		if at.y > 0.0:
			break
	check(used, "enemies take the stairs (%s)" % ((tomato.global_position - main.room.position) / TILE))
	tomato.queue_free()
	main.room.enemies.clear()
	for code: Key in [KEY_2, KEY_3, KEY_1]:
		await tap(code)
	await tap(KEY_4)
	check(main.room.enemies.size() == 3, "4 brings enemies")
	player.position = spot(3, 3)
	await frames(8)
	await shot("lk_fight")


func _test_way_home() -> void:
	for enemy in main.room.enemies.duplicate():
		enemy.queue_free()
	main.room.enemies.clear()
	main.player.position = spot(0, 0)
	await frames(4)
	await tap(KEY_E)
	await frames(14)
	await shot("lk_wrapped")
	await frames(26)
	await shot("lk_sinking")
	for i in 120:
		await frames(1)
		if not main.run.in_dungeon:
			break
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN, "home")
	await frames(18)
	await shot("lk_rising")
	await frames(90)
	var home: Vector2 = main.room.get_node("Mycelium").global_position
	check(main.player.global_position.distance_to(home) < 80.0 and main.player.sprite.material == null, "next to the Mycelium")
	await hold(KEY_D, 20)
	check(main.player.global_position.x > home.x + 20.0, "and free to walk")
	await shot("lk_home")
