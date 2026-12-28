extends "res://tests/scene_test.gd"
## What each enemy does, and how to beat it, in the practice room. Must print ENEMIES OK.

const SAVE := "user://test_enemies_save.json"
const DebugLabel := preload("res://scripts/game/debug_label.gd")
const Feel := preload("res://scripts/game/feel.gd")


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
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
	await _test_egg()
	await _test_clam()
	await _test_pearl_bounces()
	await _test_carrot()
	await _test_chili()
	await _test_rat()
	await _test_lemon()
	await _test_kettle()
	await _test_kettle_cover()
	await _test_pufferfish()
	await _test_honey()
	await _test_dough()
	await _test_dough_joins()
	await _test_cactus()
	await _test_scarab()
	await _test_scorpion()
	await _test_vulture()
	await _test_twister()
	await _test_gingerbread()
	await _test_donut()
	await _test_cupcake()
	await _test_croissant()
	await _test_macaron()
	await _test_cake_queen()
	await _test_beetrice()
	await _test_calamari()
	await _test_baron()
	await _test_cobra()
	await _test_big()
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
	main.player.global_position = spot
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
	check(tomato.global_position.x > at(17.5, 0).x and tomato.global_position.x < at(18.5, 0).x, "it only stops at the wall, even at an open door (%.2f)" % (tomato.global_position.x / TILE))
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
	while tomato.global_position.x < player.global_position.x - 1.6 * TILE:
		await frames(1)
	key(KEY_A, true)
	await tap(KEY_SPACE)
	key(KEY_A, false)
	await until(tomato, Enemy.State.DIZZY)
	check(player.vitals.health == 100.0, "a dash goes through it safely")


func _test_crowd_at_wall() -> void:
	var player := main.player
	await clear_enemy()
	player.global_position = at(-18, 0)
	var crowd: Array[Enemy] = []
	for spot: Vector2 in [Vector2(-17.6, 0), Vector2(-17.8, 0.3), Vector2(-17.8, -0.3), Vector2(-17.6, 0)]:
		crowd.append(still_enemy(at(spot.x, spot.y)))
	await frames(60)
	check(player.global_position.x > at(-18.2, 0).x, "a crowd can't shove you into a wall (%.2f)" % (player.global_position.x / TILE))
	check(crowd[0].global_position.distance_to(crowd[3].global_position) > 0.5 * TILE, "and enemies spread out")
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	check(player.global_position.x > at(-17, 0).x, "you can walk out of it")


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
	player.global_position = at(5, -1)
	# Lure it into a crate.
	await clear_enemy()
	await ready_player(at(-5, 2))
	tomato = await new_enemy(at(-4, -1))
	tomato.asleep = 1000.0
	tomato.facing = tomato.global_position.direction_to(at(-3, 2))
	tomato._direction = tomato.facing
	tomato.asleep = 0.0
	tomato._roll()
	await until(tomato, Enemy.State.DIZZY)
	check(tomato.global_position.y < at(0, 1.5).y, "a crate stops a roll too")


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
	crab.take_hit(hit_from(crab.global_position + Vector2(20, 60)))
	check(lost(crab) == 0.0, "and a bit to the side")
	crab.take_hit(hit_from(crab.global_position + Vector2(0, 60).rotated(0.6)))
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
	crab.take_hit(hit_from(player.global_position))
	check(lost(crab) == 10.0, "then the front is open")
	await shot("crab_open")
	await until(crab, Enemy.State.CHASE)
	crab.take_hit(hit_from(crab.global_position + crab.facing * 40.0))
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
	check(player.global_position.x < crab.global_position.x, "a dash gets behind it")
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
	main.player.global_position = pod.global_position - Vector2(3 * TILE, 0)
	var before := pod.global_position.distance_to(main.player.global_position)
	await frames(30)
	check(pod.global_position.distance_to(main.player.global_position) > before + 0.5 * TILE, "the pod keeps away")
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
	var other := add_enemy("garlic", at(4, 4.5))
	other.asleep = 1000.0
	near.take_hit(Hit.new(10.0, ["fire"]))
	await frames(40)
	check(lost(near) == 0.0, "nothing hurts an enemy in the smell, nor does burning")
	near.take_hit(Hit.new(10.0))
	await frames(4)
	await shot("garlic")
	other.take_hit(Hit.new(10.0))
	check(lost(other) == 10.0, "garlics don't protect each other")
	near.global_position = at(9, 3)
	near.take_hit(Hit.new(10.0))
	check(lost(near) >= 10.0, "outside it, hits count")
	near.global_position = at(5.5, 3)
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
	main.player.global_position = garlic.global_position - Vector2(2 * TILE, 0)
	await frames(40)
	check(garlic.global_position.distance_to(main.player.global_position) > 3.0 * TILE, "and shies away from you")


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
	var second := add_enemy("popcorn", at(4.3, 3))
	second.asleep = 1000.0
	var hit := Hit.new(1000.0)
	hit.push = Vector2(2.0 * TILE, 0)
	hit.weight = 1.0
	popcorn.take_hit(hit)
	await frames(15)
	check(main.room.enemies.size() == 3 and lost(near) == 0.0, "killing it lights a fuse")
	check(popcorn.global_position.x > at(1.5, 0).x, "and it can be knocked into others")
	await frames(18)
	await shot("popcorn_pop")
	check(lost(near) == 60.0, "where the pop hurts them (%s)" % lost(near))
	near.global_position = at(4.3, 4)
	second.take_hit(Hit.new(1000.0))
	second.take_hit(Hit.new(1000.0))
	await frames(33)
	check(main.room.enemies.size() == 1 and lost(near) == 120.0, "one pop each (%s)" % lost(near))


func _test_egg() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var egg := await new_enemy(at(-4, 3), "egg")
	await until(egg, Enemy.State.WINDUP)
	await until(egg, Enemy.State.ROLL)
	await until(egg, Enemy.State.CHASE)
	check(player.vitals.health == 86.0, "its headbutt costs 14 (%s)" % player.vitals.health)
	await ready_player(at(-10, 3))
	egg = await new_enemy(at(4, 3), "egg")
	egg.take_hit(Hit.new(1000.0))
	await frames(5)
	check(egg.is_yolk and egg.vitals.health == 25.0 and main.room.enemies.size() == 1, "a huge hit only breaks the shell")
	await shot("yolk")
	await frames(185)
	check(not egg.is_yolk and egg.vitals.health == 45.0, "left alone, it gets a new shell with half its health (%s)" % egg.vitals.health)
	egg.take_hit(Hit.new(45.0))
	check(egg.is_yolk, "which breaks too")
	egg.take_hit(Hit.new(25.0))
	await frames(2)
	check(main.room.enemies.is_empty(), "the yolk can be finished")


func _test_clam() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	main._clear_shots()
	var clam := await new_enemy(at(-6, 3), "clam")
	clam._cooldown = 1.0
	await frames(3)
	var from := clam.global_position
	var hit := Hit.new(10.0, ["fire"])
	hit.push = Vector2(100, 0)
	clam.take_hit(hit)
	await frames(10)
	check(lost(clam) == 0.0 and clam.vitals.active_effects().is_empty(), "nothing gets through while it's shut")
	check(clam.global_position == from, "and it can't be pushed")
	await until(clam, Enemy.State.WINDUP)
	await frames(20)
	await shot("clam_open")
	clam.take_hit(Hit.new(10.0))
	check(lost(clam) == 10.0, "it can be hurt from when it opens")
	await until(clam, Enemy.State.OPEN)
	clam.take_hit(Hit.new(10.0))
	check(lost(clam) == 20.0, "and just after spitting")
	await frames(70)
	check(player.vitals.health == 86.0, "the pearl costs 14 (%s)" % player.vitals.health)
	await until(clam, Enemy.State.CHASE)
	clam.take_hit(Hit.new(10.0))
	check(lost(clam) == 20.0, "then it's shut again")


func _test_pearl_bounces() -> void:
	await clear_enemy()
	await ready_player(at(-10, -5))
	main._clear_shots()
	await frames(2)
	var clam := await new_enemy(at(10, 5), "clam")
	clam.asleep = 1000.0
	clam._spit(Vector2(1, 0))
	await frames(2)
	var pearl: Node2D = get_nodes_in_group("shots")[0]
	var ways: Array[Vector2] = [pearl._direction]
	for i in 600:
		await frames(1)
		if not is_instance_valid(pearl) or pearl.is_queued_for_deletion():
			break
		check(absf(pearl.global_position.x - main.room.position.x) < 18.5 * TILE, "stays in the room")
		if pearl._direction != ways.back():
			ways.append(pearl._direction)
	check(ways == ([Vector2.RIGHT, Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]), "bounces off two walls (%s)" % [ways])
	check(not is_instance_valid(pearl), "and breaks on the third")
	# At an angle, it keeps going the same way along the wall.
	clam._spit(Vector2(1, -1).normalized())
	await frames(2)
	pearl = get_nodes_in_group("shots")[0]
	while pearl._direction.x > 0.0:
		await frames(1)
	check(pearl._direction.is_equal_approx(Vector2(-1, -1).normalized()), "bounces like a ball (%s)" % pearl._direction)
	main._clear_shots()


func _test_carrot() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var carrot := await new_enemy(at(-7, 3), "carrot")
	await frames(20)
	await shot("carrot_digging")
	check(player._fighters_in(carrot.global_position, 40.0, 4).is_empty(), "nothing can hit it underground")
	await until(carrot, Enemy.State.WINDUP)
	await frames(15)
	await shot("carrot_cracks")
	check(player.vitals.health == 100.0, "cracks don't hurt")
	await until(carrot, Enemy.State.OPEN)
	check(player.vitals.health == 82.0, "standing still costs 18 (%s)" % player.vitals.health)
	check(carrot in player._fighters_in(carrot.global_position, 40.0, 4), "now it can be hit")
	await frames(5)
	await shot("carrot_stuck")
	await until(carrot, Enemy.State.CHASE)
	check(player._fighters_in(carrot.global_position, 40.0, 4).is_empty(), "until it's gone again")
	await ready_player(at(0, 3))
	await until(carrot, Enemy.State.WINDUP)
	var cracks: Vector2 = carrot._spot
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	await until(carrot, Enemy.State.OPEN)
	check(player.vitals.health == 100.0, "walking away dodges it")
	check(carrot.global_position.distance_to(cracks) < 0.4 * TILE, "it comes up where the cracks were (%.2f)" % (carrot.global_position.distance_to(cracks) / TILE))
	# Out of reach for good, it still has to come up.
	carrot = await new_enemy(at(-7, 3), "carrot")
	carrot._cooldown = 1000.0
	for i in 420:
		await frames(1)
		if carrot.state == Enemy.State.OPEN:
			break
	check(carrot.state == Enemy.State.OPEN, "can't stay down forever")


func _test_chili() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 1))
	main._clear_shots()
	var chili := await new_enemy(at(4.2, 1), "chili")
	chili._cooldown = 3.0
	await frames(120)
	var flames := get_nodes_in_group("shots")
	check(flames.size() > 8, "leaves a trail (%d)" % flames.size())
	check(player.vitals.health == 100.0, "which hurts nobody who stays out of it")
	await shot("chili_ring")
	var oldest: Node2D = flames[0]
	player.global_position = oldest.global_position
	await frames(3)
	check(player.vitals.health == 92.0, "standing in it costs 8 (%s)" % player.vitals.health)
	await ready_player(at(0, 1))
	player.global_position = chili.global_position
	await frames(2)
	check(player.vitals.health == 100.0, "fresh flames and the chili itself don't hurt (%s)" % player.vitals.health)
	player.global_position = at(0, 1)
	await until(chili, Enemy.State.OPEN)
	check(chili.velocity == Vector2.ZERO, "has to stop for breath")
	chili.take_hit(Hit.new(1000.0))
	await frames(35)
	check(get_nodes_in_group("shots").is_empty(), "its fire goes out with it")


func _test_rat() -> void:
	var player := main.player
	main.run.in_dungeon = true
	main.run.bag = {"egg:3": 1} as Dictionary[String, int]
	await clear_enemy()
	await ready_player(at(-8, 3))
	var rat := await new_enemy(at(-4, 3), "rat")
	await until(rat, Enemy.State.ROLL)
	await until(rat, Enemy.State.CHASE)
	check(rat.carrying == "egg:3" and main.run.bag.is_empty() and player.vitals.health == 95.0, "takes something out of the bag")
	check("Prime Egg" in main.message.text, "and you're told (%s)" % main.message.text)
	await frames(30)
	await shot("rat_running")
	check(rat.global_position.distance_to(player.global_position) > 3.0 * TILE, "then runs")
	var lucky := [false]
	rat.left.connect(func() -> void: lucky[0] = true)
	for i in 600:
		if lucky[0]:
			break
		await frames(1)
	await frames(2)
	check(lucky[0] and main.room.enemies.is_empty() and "got away" in main.message.text, "and gets away if you let it")
	# With nothing to take, it stays and bites.
	await ready_player(at(-8, 3))
	rat = await new_enemy(at(-4, 3), "rat")
	await until(rat, Enemy.State.ROLL)
	await until(rat, Enemy.State.CHASE)
	check(rat.carrying == "" and player.vitals.health == 95.0, "an empty bag has nothing to steal")
	# Dodged.
	main.run.bag = {"egg:3": 1} as Dictionary[String, int]
	player._safe_left = 100.0
	await until(rat, Enemy.State.ROLL)
	await until(rat, Enemy.State.CHASE)
	check(rat.carrying == "" and main.run.bag_size() == 1, "a dodged bite takes nothing")
	player._safe_left = 0.0
	# Dying gives it back, as in a dungeon room.
	rat.carrying = "salt:3"
	main.room.info.kind = FloorPlan.Kind.FIGHT
	main.room.info.cleared = true
	rat.take_hit(Hit.new(1000.0))
	await frames(1)
	var dropped := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node).map(func(node: Node) -> String: return node.item)
	check("salt:3" in dropped and dropped.any(func(item: String) -> bool: return item.begins_with("cheese:")), "caught, it drops that and its cheese (%s)" % [dropped])
	for node in main.room.get_children():
		if "item" in node:
			node.queue_free()
	main.room.info.kind = FloorPlan.Kind.PRACTICE
	main.run.bag.clear()
	main.run.in_dungeon = false
	await frames(2)


func _test_lemon() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(-4, 3))
	main._clear_shots()
	var lemon := await new_enemy(at(4, 3), "lemon")
	lemon._cooldown = 0.0
	await until(lemon, Enemy.State.WINDUP)
	await until(lemon, Enemy.State.CHASE)
	await frames(25)
	await shot("lemon_lob")
	check(player.vitals.health == 100.0, "the juice takes a while to land")
	lemon.asleep = 1000.0
	await frames(30)
	check(player.vitals.health == 86.0, "standing still costs 14 (%s)" % player.vitals.health)
	await frames(50)
	await shot("lemon_puddle")
	check(player.vitals.health == 79.0, "and the puddle 7 more (%s)" % player.vitals.health)
	# It lands even if the lemon is gone, but not on someone who left.
	main._clear_shots()
	await ready_player(at(-4, 3))
	lemon._lob(player.global_position, 0.0)
	lemon.take_hit(Hit.new(1000.0))
	await frames(2)
	player.global_position = at(-9, 3)
	await frames(70)
	check(get_nodes_in_group("shots").size() == 1 and player.vitals.health == 100.0, "stepping away dodges it")
	# On the move, the second one lands ahead.
	main._clear_shots()
	await ready_player(at(-6, 3))
	lemon = await new_enemy(at(4, -3), "lemon")
	lemon._cooldown = 1.0
	key(KEY_D, true)
	await until(lemon, Enemy.State.WINDUP)
	await until(lemon, Enemy.State.CHASE)
	var spots := get_nodes_in_group("shots").map(func(node: Node2D) -> float: return node.global_position.x)
	key(KEY_D, false)
	check(spots.size() == 2 and absf(spots[1] - spots[0]) > 3.0 * TILE, "one at you and one ahead (%s)" % [spots])
	main._clear_shots()
	await ready_player(at(3, -3))
	var before := lemon.global_position.distance_to(player.global_position)
	await frames(60)
	check(lemon.global_position.distance_to(player.global_position) > before, "it keeps away")
	main._clear_shots()


func _test_kettle() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var kettle := await new_enemy(at(-5, 3), "kettle")
	await until(kettle, Enemy.State.WINDUP)
	await frames(30)
	check(player.vitals.health == 100.0, "whistling doesn't hurt")
	await until(kettle, Enemy.State.OPEN)
	await frames(4)
	await shot("kettle_steam")
	check(player.vitals.health == 85.0, "standing in the steam costs 15 (%s)" % player.vitals.health)
	check(kettle._steam.reach > 17.0 * TILE, "it goes on to the wall (%.1f)" % (kettle._steam.reach / TILE))
	# Close to it, even a slow walk round is faster than it turns.
	await clear_enemy()
	await ready_player(at(0, 3))
	kettle = await new_enemy(at(-2, 3), "kettle")
	await until(kettle, Enemy.State.WINDUP)
	player.global_position = kettle.global_position + Vector2(0, 2.0 * TILE)
	await until(kettle, Enemy.State.OPEN)
	var angle := PI / 2.0
	while kettle.state == Enemy.State.OPEN:
		angle += 0.4 * 600.0 / 100.0 / 2.0 / 60.0  # 40% of walking speed, at two tiles
		player.global_position = kettle.global_position + Vector2.from_angle(angle) * 2.0 * TILE
		await frames(1)
	check(player.vitals.health == 100.0, "walking round with it is safe (%s)" % player.vitals.health)
	check(kettle.state == Enemy.State.DIZZY and kettle._steam == null, "then it cools down")
	await until(kettle, Enemy.State.CHASE)


func _test_kettle_cover() -> void:
	var player := main.player
	await clear_enemy()
	var crate := Vector2i.MAX
	for cell in main.room.tiles.get_used_cells():
		if main.room.is_solid(cell) and not main.room.is_door(cell) and absi(cell.x) < 11:
			crate = cell
			break
	var middle: Vector2 = main.room.centre_of(crate)
	await ready_player(middle + Vector2(-1.2 * TILE, 0))
	var kettle := await new_enemy(middle + Vector2(3.0 * TILE, 0), "kettle")
	kettle.state = Enemy.State.WINDUP
	kettle._state_left = 0.02
	kettle.facing = Vector2.LEFT
	await until(kettle, Enemy.State.OPEN)
	await frames(60)
	check(player.vitals.health == 100.0 and kettle._steam.reach < 3.0 * TILE, "a crate stops the steam (%s)" % player.vitals.health)
	kettle.take_hit(Hit.new(1000.0))
	await frames(2)


func _test_pufferfish() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(-3, 3))
	main._clear_shots()
	var fish := await new_enemy(at(-2, 3), "pufferfish")
	await frames(60)
	check(player.vitals.health == 100.0 and get_nodes_in_group("shots").is_empty(), "leaves you alone")
	for i in 5:
		fish.take_hit(Hit.new(10.0))
		await frames(48)  # as slow as the Frying Pan
	check(lost(fish) == 50.0 and fish.state == Enemy.State.CHASE, "slow hits don't anger it")
	for i in 3:
		check(fish.state == Enemy.State.CHASE, "%d quick ones don't yet" % i)
		fish.take_hit(Hit.new(5.0))
		await frames(12)
	check(fish.state == Enemy.State.WINDUP, "three quick ones do")
	fish.take_hit(Hit.new(100.0))
	check(lost(fish) == 65.0, "and nothing gets through while it's puffed up (%s)" % lost(fish))
	await shot("pufferfish_puffed")
	await until(fish, Enemy.State.OPEN)
	await frames(1)
	check(get_nodes_in_group("shots").size() == 12, "it fires 12 spikes (%d)" % get_nodes_in_group("shots").size())
	await frames(6)
	await shot("pufferfish_spikes")
	await frames(20)
	check(player.vitals.health == 86.0, "a spike costs 14 (%s)" % player.vitals.health)
	for i in 4:
		fish.take_hit(Hit.new(5.0))
		await frames(3)
	check(fish.state == Enemy.State.OPEN and lost(fish) == 85.0, "flat, it doesn't mind")
	await until(fish, Enemy.State.CHASE)
	main._clear_shots()


func _test_honey() -> void:
	var player := main.player
	await clear_enemy()
	await ready_player(at(0, 3))
	var honey := await new_enemy(at(-4, 3), "honey")
	await until(honey, Enemy.State.ROLL)
	await until(honey, Enemy.State.OPEN)
	check(player.is_held() and player.vitals.health == 100.0, "it holds on, which doesn't hurt")
	var from := player.global_position
	key(KEY_D, true)
	await frames(30)
	await shot("honey_hold")
	check(player.global_position.distance_to(from) < 2.0, "you can't walk")
	await frames(60)
	key(KEY_D, false)
	check(not player.is_held() and player.global_position.x > from.x + 10.0, "it lets go by itself")
	check(not player.hold(1.0), "and nothing can hold you right after")
	await ready_player(at(0, 3))
	await frames(60)
	honey = await new_enemy(at(-4, 3), "honey")
	await until(honey, Enemy.State.OPEN)
	from = player.global_position
	key(KEY_D, true)
	await tap(KEY_SPACE)
	await frames(14)
	key(KEY_D, false)
	check(not player.is_held() and player.global_position.x > from.x + 2.0 * TILE, "a dash gets you free")
	await frames(3)
	check(honey.state == Enemy.State.CHASE and honey._cooldown > 2.0, "and it has to rest")
	await ready_player(at(0, 3))
	await frames(120)
	honey = await new_enemy(at(-4, 3), "honey")
	await until(honey, Enemy.State.OPEN)
	honey.take_hit(Hit.new(1000.0))
	check(not player.is_held(), "killing it does too")
	await frames(2)


func _test_dough() -> void:
	await clear_enemy()
	await ready_player(at(-11, 3))
	var dough := await new_enemy(at(3, 3), "dough")
	check(dough.ingredient() == "bread", "the big one drops bread")
	dough.take_hit(Hit.new(1000.0))
	await frames(12)
	var halves := main.room.enemies.duplicate()
	check(halves.size() == 2 and halves.all(func(piece: Enemy) -> bool: return piece.vitals.max_health == 45.0 and piece.ingredient() == ""), "it splits in two, which drop nothing (%d)" % halves.size())
	check(halves[0].global_position.distance_to(halves[1].global_position) > 1.3 * TILE, "that fly apart")
	await shot("dough_split")
	for piece: Enemy in halves:
		piece.take_hit(Hit.new(1000.0))
	await frames(12)
	var quarters := main.room.enemies.duplicate()
	check(quarters.size() == 4, "then in four (%d)" % quarters.size())
	for piece: Enemy in quarters:
		piece.take_hit(Hit.new(1000.0))
	await frames(2)
	check(main.room.enemies.is_empty(), "and that's it")
	# It fights, too.
	await ready_player(at(0, 3))
	dough = await new_enemy(at(-4, 3), "dough")
	await until(dough, Enemy.State.ROLL)
	await until(dough, Enemy.State.CHASE)
	check(main.player.vitals.health == 84.0, "its hop costs 16 (%s)" % main.player.vitals.health)


func _test_dough_joins() -> void:
	await clear_enemy()
	await ready_player(at(-11, 3))
	var pieces: Array[Enemy] = [add_enemy("dough_half", at(3, 3)), add_enemy("dough_half", at(3, 4))]
	for piece in pieces:
		piece._stats = piece._stats.duplicate()
		piece._stats.stats = {"max_health": 45, "attack_damage": 0, "move_speed": 0}
	pieces[1]._stats = pieces[0]._stats
	pieces[0].take_hit(Hit.new(15.0))
	await frames(110)
	check(main.room.enemies.size() == 2, "pieces don't join right away")
	await frames(60)
	check(main.room.enemies.size() == 1 and main.room.enemies[0]._stats.name == "Dough", "but they do if they stay together")
	check(main.room.enemies[0].vitals.health == 75.0 and main.room.enemies[0].ingredient() == "", "with what health they had left, and no second drop (%s)" % main.room.enemies[0].vitals.health)
	await shot("dough_joined")
	pieces = [await new_enemy(at(3, 2), "dough_quarter"), add_enemy("dough_quarter", at(3, 5))]
	for piece in pieces:
		piece._stats = piece._stats.duplicate()
		piece._stats.stats = {"max_health": 18, "attack_damage": 0, "move_speed": 0}
	await frames(170)
	check(main.room.enemies.size() == 2, "kept apart, they don't")


func small_ones() -> Array:
	return main.room.enemies.filter(func(enemy: Enemy) -> bool: return enemy._stats.name == "Small cactus")


func _test_cactus() -> void:
	var player := main.player
	await clear_enemy()
	main._clear_shots()
	await ready_player(at(4, 4))
	var cactus := await new_enemy(at(-2, 4), "cactus")
	cactus._cooldown = 0.0
	await until(cactus, Enemy.State.WINDUP)
	await until(cactus, Enemy.State.CHASE)
	cactus._cooldown = 1000.0
	await frames(30)
	await shot("cactus_seeds")
	check(small_ones().is_empty(), "seeds are shown first")
	await frames(40)
	check(small_ones().size() == 5 and small_ones().all(func(small: Enemy) -> bool: return small.global_position.x > at(5, 0).x), "a row grows behind you (%d)" % small_ones().size())
	check(player.vitals.health == 100.0, "which doesn't hurt if you stay out of it")
	key(KEY_D, true)
	await frames(50)
	check(player.global_position.x < at(5.5, 0).x, "it's in the way (%.1f)" % (player.global_position.x / TILE))
	key(KEY_D, false)
	# Others walk through.
	player.global_position = at(0, 4)
	var other := add_enemy("scorpion", at(8, 4))
	other._cooldown = 1000.0
	await frames(75)
	check(other.global_position.x < at(4.5, 0).x, "but not in theirs (%.1f)" % ((other.global_position.x - at(0, 0).x) / TILE))
	other.vitals.kill()
	await ready_player(at(4, 4))
	for small: Enemy in small_ones().filter(func(it: Enemy) -> bool: return absf(it.global_position.y - at(0, 4).y) < 0.6 * TILE):
		small.take_hit(Hit.new(15.0))
	key(KEY_D, true)
	await frames(40)
	key(KEY_D, false)
	check(player.global_position.x > at(6.5, 0).x, "cut one down and you're out (%.1f)" % (player.global_position.x / TILE))
	await ready_player(at(4, 4))
	# The fourth goes straight at you.
	for i in 3:
		cactus._cooldown = 0.0
		await frames(90)
	await shot("cactus_rows")
	check(player.vitals.health == 86.0, "standing still costs 14 (%s)" % player.vitals.health)
	check(small_ones().size() <= 15, "never too many (%d)" % small_ones().size())
	cactus.take_hit(Hit.new(1000.0))
	await frames(3)
	check(main.room.enemies.is_empty(), "they go with it")


func balls() -> Array:
	return main.room.enemies.filter(func(enemy: Enemy) -> bool: return enemy._stats.name == "Date ball")


func from_front(who: Node2D, damage: float) -> Hit:
	var hit := Hit.new(damage)
	hit.from = who.global_position + who.facing * 100.0
	hit.push = -who.facing * 10.0
	return hit


func _test_scarab() -> void:
	var player := main.player
	await ready_player(at(8, 4))
	var scarab := await new_enemy(at(-8, 4), "scarab")
	await frames(20)
	var small: float = scarab.ball
	await frames(60)
	check(scarab.ball > small + 0.1, "its ball grows on the way (%.2f)" % scarab.ball)
	scarab.take_hit(from_front(scarab, 10.0))
	check(lost(scarab) == 0.0 and not scarab.is_weak(), "and stops hits from the front")
	for i in 10:
		if scarab.ball > 0.0:
			scarab.take_hit(from_front(scarab, 10.0))
	check(lost(scarab) == 0.0 and scarab.state == Enemy.State.DIZZY and scarab.is_weak(), "until they break it")
	scarab.take_hit(from_front(scarab, 10.0))
	check(lost(scarab) == 15.0, "then it's dizzy (%s)" % lost(scarab))
	# Standing still, you get rolled over.
	scarab = await new_enemy(at(1, 4), "scarab")
	scarab._cooldown = 0.0
	scarab.ball = 0.6
	await until(scarab, Enemy.State.WINDUP)
	await frames(30)
	await shot("scarab_aims")
	await until(scarab, Enemy.State.OPEN)
	await frames(25)
	await shot("scarab_ball")
	check(balls().size() == 1 and scarab.is_weak(), "it lets the ball roll, and has none")
	await frames(60)
	check(player.vitals.health < 85.0 and player.vitals.health > 75.0, "which hurts (%s)" % player.vitals.health)
	await frames(60)
	check(balls().is_empty(), "and breaks at the wall")
	# Hit it back.
	await ready_player(at(8, 4))
	scarab = await new_enemy(at(1, 4), "scarab")
	var beside := still_enemy(at(3, 4))
	beside.global_position = at(-2, 4)
	scarab._cooldown = 0.0
	scarab.ball = 0.8
	await until(scarab, Enemy.State.OPEN)
	await frames(15)
	var ball: Enemy = balls()[0]
	var hit := Hit.new(10.0)
	hit.push = Vector2(-10, 0)
	ball.take_hit(hit)
	check(ball.is_yours and lost(ball) == 0.0, "a hit turns the ball round")
	await frames(6)
	await shot("scarab_ball_back")
	await frames(30)
	check(lost(scarab) > 30.0 and scarab.state == Enemy.State.DIZZY, "it rolls over the Scarab (%s)" % lost(scarab))
	check(lost(beside) > 30.0 and player.vitals.health == 100.0, "and others, but not you (%s)" % lost(beside))


func _test_scorpion() -> void:
	var player := main.player
	for cured: bool in [false, true]:
		await clear_enemy()
		await ready_player(at(0, 4))
		var scorpion := await new_enemy(at(-3, 4), "scorpion")
		await until(scorpion, Enemy.State.ROLL)
		await until(scorpion, Enemy.State.CHASE)
		check(player.vitals.health == 96.0 and scorpion.venom > 3.0, "the sting hardly hurts (%s)" % player.vitals.health)
		check("Stung" in main.message.text, "but you're told")
		await frames(60)
		await shot("scorpion_venom")
		check(scorpion.global_position.distance_to(player.global_position) > 3.0 * TILE, "then it runs")
		if cured:
			scorpion.take_hit(Hit.new(1.0))
			check(scorpion.venom == 0.0, "any hit cures you")
			scorpion._cooldown = 1000.0
		await frames(200)
		check(player.vitals.health == (96.0 if cured else 68.0), "%s venom (%s)" % ["no" if cured else "28 from the", player.vitals.health])
	await ready_player(at(0, 4))
	var missed := await new_enemy(at(-3, 4), "scorpion")
	player._safe_left = 100.0
	await until(missed, Enemy.State.ROLL)
	await until(missed, Enemy.State.CHASE)
	check(missed.venom == 0.0, "a dodged sting does nothing")
	player._safe_left = 0.0


func _test_vulture() -> void:
	var player := main.player
	await ready_player(at(0, 4))
	var vulture := await new_enemy(at(5, 4), "vulture")
	vulture._cooldown = 1000.0
	await frames(120)
	var away := vulture.global_position.distance_to(player.global_position) / TILE
	check(away > 4.0 and away < 7.0 and player.vitals.health == 100.0, "circles around you (%.1f)" % away)
	vulture._cooldown = 0.0
	await until(vulture, Enemy.State.WINDUP)
	await frames(25)
	await shot("vulture_aims")
	await until(vulture, Enemy.State.OPEN)
	check(player.vitals.health == 82.0 and vulture.is_weak(), "dives at you, then sits there (%s)" % player.vitals.health)
	await until(vulture, Enemy.State.CHASE)
	vulture._cooldown = 0.0
	await until(vulture, Enemy.State.WINDUP)
	await ready_player(at(0, -3))
	await until(vulture, Enemy.State.OPEN)
	check(player.vitals.health == 100.0, "unless you've moved")
	# Something to eat.
	vulture._cooldown = 1000.0
	main.room._add_pickup("egg:3", Vector2(-160, 128))
	for i in 300:
		if vulture._eating:
			break
		await frames(1)
	await frames(30)
	await shot("vulture_eats")
	check(vulture.eaten.is_empty() and vulture.progress() > 0.3, "eating takes a moment")
	await frames(50)
	check(vulture.eaten == (["egg:3"] as Array[String]) and pickups_left() == 0 and vulture._power() == 23.0, "then it's stronger (%s)" % vulture._power())
	main.room._add_pickup("salt:1", Vector2(-160, 128))
	for i in 300:
		if vulture._eating:
			break
		await frames(1)
	player.global_position = at(-5, 4)
	await frames(4)
	check(pickups_left() == 0 and not vulture._eating and vulture.eaten.size() == 1, "you can be faster")
	# Dying gives it all back, even over a wall, as in a dungeon room.
	player.global_position = at(0, -3)
	main.room.info.kind = FloorPlan.Kind.FIGHT
	vulture.global_position = at(17.9, -8.9)
	vulture.take_hit(Hit.new(1000.0))
	await frames(3)
	main.room.info.kind = FloorPlan.Kind.PRACTICE
	var left := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node and node.count > 0)
	check(left.any(func(pickup: Node) -> bool: return pickup.item == "egg:3"), "it drops what it ate (%d)" % left.size())
	for pickup: Node in left:
		check(not main.room.is_solid(main.room.cell_at(pickup.global_position)), "where you can get it")
		pickup.queue_free()


func pickups_left() -> int:
	return main.room._food().filter(func(pickup: Node) -> bool: return not pickup.is_queued_for_deletion()).size()


func _test_twister() -> void:
	var player := main.player
	await ready_player(at(3, 4))
	var twister := await new_enemy(at(-1, 4), "twister")
	twister._cooldown = 0.0
	await until(twister, Enemy.State.WINDUP)
	var from := player.global_position.x
	await frames(40)
	check(player.global_position.x == from, "the wind is shown first")
	await until(twister, Enemy.State.OPEN)
	# A shot straight at it misses.
	await aim_at(twister)
	await click(MOUSE_BUTTON_LEFT)
	await frames(12)
	await shot("twister_blows")
	await frames(20)
	check(lost(twister) == 0.0 or shots != "", "shots bend away (%s)" % lost(twister))
	check(player.global_position.x < from - 0.5 * TILE, "it pulls you in")
	key(KEY_D, true)
	var here := player.global_position.x
	await frames(30)
	check(player.global_position.x > here, "but you can walk against it")
	key(KEY_D, false)
	await frames(100)
	check(player.vitals.health < 100.0, "touching it hurts (%s)" % player.vitals.health)
	await until(twister, Enemy.State.DIZZY)
	check(twister.is_weak() and not twister.is_blowing(), "then it's out of breath")
	twister.global_position = at(-1, 4)
	await ready_player(at(3, 4))
	await aim_at(twister)
	await click(MOUSE_BUTTON_LEFT)
	await frames(20)
	check(lost(twister) == 10.0, "and shots go straight again (%s)" % lost(twister))


func coils() -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return "gap_size" in node and not node.is_queued_for_deletion())


func _test_cobra() -> void:
	var player := main.player
	await clear_enemy()
	main._clear_shots()
	await ready_player(at(4, 4))
	var cobra: Node2D = await new_enemy(at(0, 4), "cobra")
	cobra._cooldown = 0.0
	await until(cobra, Enemy.State.WINDUP)
	await frames(20)
	await shot("cobra_aims")
	check(player.vitals.health == 100.0, "strikes are shown first")
	var strikes := 0
	for i in 3:
		await until(cobra, Enemy.State.ROLL)
		strikes += 1
		while cobra.state == Enemy.State.ROLL:
			await frames(1)
	check(cobra.state == Enemy.State.CHASE, "three in a row")
	check(player.vitals.health <= 82.0, "standing still costs 18 or more (%s)" % player.vitals.health)
	# Out through the gap.
	for how: String in ["gap", "stay"]:
		await ready_player(at(4, 2))
		cobra._turn = 1
		cobra.global_position = at(0, 2)
		cobra.state = Enemy.State.CHASE
		cobra._cooldown = 0.0
		await until(cobra, Enemy.State.OPEN)
		await frames(2)
		var coil: Node2D = coils()[0]
		await frames(55)
		await shot("cobra_coil_shown")
		check(player.vitals.health == 100.0 and not coil.is_real(), "the coil is shown first")
		if how == "gap":
			var way := Vector2.from_angle(coil.gap)
			for i in 50:
				player.global_position = coil.global_position + way * 3.6 * i
				await frames(1)
		await frames(40)
		await shot("cobra_coil_" + how)
		await frames(130)
		if how == "gap":
			check(player.vitals.health == 100.0 and cobra.state == Enemy.State.DIZZY, "out of the gap you're safe, and it's dizzy (%s)" % player.vitals.health)
			await shot("cobra_dizzy")
		else:
			check(player.vitals.health == 68.0 and cobra.state != Enemy.State.DIZZY, "or it squeezes you (%s)" % player.vitals.health)
	# There's always a way out without a wall, from every open spot where one exists.
	cobra._cooldown = 1000.0
	cobra.vitals.health = 200.0
	await frames(2)
	check(cobra.angry, "furious at half health")
	await ready_player(at(4, 4))
	cobra.state = Enemy.State.CHASE
	cobra._turn = 1
	cobra._cooldown = 0.0
	await until(cobra, Enemy.State.OPEN)
	await frames(2)
	check(coils()[0].turn != 0.0, "then the gap goes round")
	cobra.take_hit(Hit.new(1000.0))
	await frames(3)
	check(coils().is_empty() and main.room.enemies.is_empty(), "it all goes with it")


func _test_gingerbread() -> void:
	var player := main.player
	await ready_player(at(4, 4))
	var ginger := await new_enemy(at(-4, 4), "gingerbread")
	ginger._cooldown = 1000.0
	await frames(5)
	var y := ginger.global_position.y
	key(KEY_W, true)
	await frames(30)
	key(KEY_W, false)
	check(ginger.global_position.y < y - 1.0 * TILE, "steps aside like you (%.1f)" % ((ginger.global_position.y - y) / TILE))
	await frames(5)
	var x := ginger.global_position.x
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	check(ginger.global_position.x < x - 0.3 * TILE, "and walks off when you do (%.1f)" % ((ginger.global_position.x - x) / TILE))
	# Standing still, you're out of its reach. Walk to the middle and it lands on you.
	for meet: bool in [false, true]:
		await ready_player(at(3, 4))
		ginger.global_position = at(-1.5, 4)
		ginger.state = Enemy.State.CHASE
		ginger._cooldown = 0.0
		await until(ginger, Enemy.State.WINDUP)
		await frames(34)
		await shot("gingerbread_aims")
		if meet:
			player.global_position = ginger._spot
		await until(ginger, Enemy.State.OPEN)
		check(player.vitals.health == (80.0 if meet else 100.0), "leaps where you'd meet (%s)" % player.vitals.health)
		check(ginger.is_weak(), "and is stuck there")


func _test_donut() -> void:
	var player := main.player
	await ready_player(at(-4, 4))
	var donut := await new_enemy(at(2, 4), "donut")
	donut._cooldown = 1000.0
	await frames(30)
	donut._cooldown = 1000.0
	donut.global_position = at(2, 4)
	await aim_at(donut)
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	check(lost(donut) == 0.0, "shots from the front fly through the hole (%s)" % lost(donut))
	donut.asleep = 1000.0
	donut.facing = Vector2.UP
	await aim_at(donut)
	await click(MOUSE_BUTTON_LEFT)
	await frames(30)
	check(lost(donut) == 10.0, "from the side they hit (%s)" % lost(donut))
	donut.asleep = 0.0
	await ready_player(at(-4, 4))
	donut.global_position = at(2, 4)
	donut.state = Enemy.State.CHASE
	donut._cooldown = 0.0
	await until(donut, Enemy.State.WINDUP)
	await frames(20)
	await shot("donut_aims")
	await until(donut, Enemy.State.ROLL)
	var slow: float = donut.roll_speed()
	player.global_position = at(-10, -5)
	player._safe_left = 100.0
	for i in 400:
		if donut.bounced >= 2:
			break
		await frames(1)
	await shot("donut_rolls")
	check(donut.roll_speed() > slow * 1.4 and donut.pips() == 4, "every wall makes it faster (%d)" % donut.bounced)
	await until(donut, Enemy.State.DIZZY)
	check(donut.is_weak() and not donut.lets_through(donut.facing), "until it's dizzy, without a way through")
	player._safe_left = 0.0


func _frostings() -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return "_heals_you" in node and not node.is_queued_for_deletion())


func _test_cupcake() -> void:
	var player := main.player
	for how: String in ["friend", "you", "gone"]:
		await clear_enemy()
		main._clear_shots()
		await ready_player(at(0, -5))
		var friend := still_enemy(at(5, 4))
		friend.vitals.health = 20.0
		var cupcake := add_enemy("cupcake", at(-5, 4))
		cupcake._cooldown = 0.0
		for i in 120:
			if not _frostings().is_empty():
				break
			await frames(1)
		check(_frostings().size() == 1, "throws frosting to a hurt friend")
		cupcake._cooldown = 1000.0
		player.vitals.health = 50.0
		await frames(20)
		await shot("cupcake_frosting")
		if how == "you":
			player.global_position = at(0, 4)
		elif how == "gone":
			friend.take_hit(Hit.new(1000.0))
		await frames(170)
		check(_frostings().is_empty(), "it gets there")
		if how == "friend":
			check(friend.vitals.health == 50.0, "and heals it (%s)" % friend.vitals.health)
		elif how == "you":
			check(friend.vitals.health == 20.0 and player.vitals.health == 58.0, "or you, if you get in between (%s, %s)" % [friend.vitals.health, player.vitals.health])
	await ready_player(at(0, 4))
	var alone := await new_enemy(at(-6, 4), "cupcake")
	alone._cooldown = 0.0
	await until(alone, Enemy.State.WINDUP)
	await until(alone, Enemy.State.CHASE)
	alone._cooldown = 1000.0
	await frames(30)
	check(player.vitals.health == 100.0, "alone it lobs cherries, which you see coming")
	await frames(40)
	check(player.vitals.health == 88.0, "at you (%s)" % player.vitals.health)


func _test_croissant() -> void:
	var player := main.player
	for how: String in ["stay", "dodge"]:
		await ready_player(at(1, 4))
		var croissant := await new_enemy(at(-4, 4), "croissant")
		croissant._cooldown = 0.0
		await until(croissant, Enemy.State.WINDUP)
		var from := croissant.global_position
		check(croissant.spot_at(0.5).distance_to(player.global_position) < 1.0, "its curve goes through you")
		await frames(20)
		await shot("croissant_aims")
		if how == "dodge":
			player.global_position = at(-1.5, 4)  # inside the loop
		await until(croissant, Enemy.State.ROLL)
		check(player.vitals.health == 100.0, "shown first")
		await frames(20)
		await shot("croissant_flies")
		await until(croissant, Enemy.State.OPEN)
		check(croissant.global_position.distance_to(from) < 2.0 and croissant.is_weak(), "comes back to where it was")
		check(player.vitals.health == (83.0 if how == "stay" else 100.0), "%s (%s)" % [how, player.vitals.health])


func _test_macaron() -> void:
	var player := main.player
	await ready_player(at(0, 2))
	var first := await new_enemy(at(-4, 2), "macaron")
	first._cooldown = 1000.0
	await frames(200)
	var second: Node2D = first.other
	check(main.room.enemies.size() == 2 and second.other == first, "there are two")
	var between := Geometry2D.get_closest_point_to_segment(player.global_position, first.global_position, second.global_position)
	check(between.distance_to(player.global_position) < 0.7 * TILE, "with you in the middle")
	first._cooldown = 0.0
	await until(first, Enemy.State.WINDUP)
	await frames(35)
	await shot("macaron_aims")
	check(player.vitals.health == 100.0, "the cream is shown first")
	await until(first, Enemy.State.OPEN)
	await frames(5)
	await shot("macaron_cream")
	check(player.vitals.health == 85.0, "then it hurts (%s)" % player.vitals.health)
	player.global_position = at(0, -6)
	# One alone comes back.
	first.take_hit(Hit.new(1000.0))
	await frames(100)
	await shot("macaron_down")
	check(first.is_down and main.room.enemies.size() == 2 and first.collision_layer == 0, "one alone only falls apart")
	await frames(90)
	check(not first.is_down and first.vitals.health == 45.0, "and is back after 3 seconds (%s)" % first.vitals.health)
	second.take_hit(Hit.new(1000.0))
	await frames(30)
	check(second.is_down, "either of them")
	first.take_hit(Hit.new(1000.0))
	await frames(3)
	check(main.room.enemies.is_empty(), "both at once are gone")


func cuts() -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return "steps" in node and not node.is_queued_for_deletion())


func _test_cake_queen() -> void:
	var player := main.player
	await clear_enemy()
	main._clear_shots()
	await ready_player(at(4, 2))
	var queen: Node2D = await new_enemy(at(0, 2), "cake_queen")
	queen._cooldown = 0.0
	await until(queen, Enemy.State.WINDUP)
	await frames(30)
	await shot("queen_aims")
	check(player.vitals.health == 100.0, "hops are shown first")
	await until(queen, Enemy.State.ROLL)
	await until(queen, Enemy.State.WINDUP)
	check(player.vitals.health == 80.0, "she lands on you (%s)" % player.vitals.health)
	await ready_player(at(8, 2))
	await until(queen, Enemy.State.ROLL)
	await until(queen, Enemy.State.CHASE)
	# The cake, by heart and without thinking.
	for knows: bool in [true, false]:
		await ready_player(at(4, 2))
		queen.global_position = at(0, 2)
		queen.state = Enemy.State.CHASE
		queen._turn = 1
		queen._cooldown = 0.0
		await until(queen, Enemy.State.OPEN)
		await frames(20)
		await shot("queen_shows")
		var cake: Node2D = cuts()[0]
		check(cake.global_position.distance_to(player.room_centre) < 0.2 * TILE, "in the middle of the room")
		check(cake.steps.size() == 3, "three to remember")
		for step in 3:
			var good := Vector2.from_angle(TAU * (cake.steps[step] + 1) / 6.0) * 2.5 * TILE
			player.global_position = cake.global_position + (good if knows else -good)
			while is_instance_valid(cake) and cake._done <= step:
				await frames(1)
			if step == 0:
				await frames(3)
				await shot("queen_cuts")
		await frames(30)
		if knows:
			check(player.vitals.health == 100.0, "the slices she left out are safe (%s)" % player.vitals.health)
		else:
			check(player.vitals.health == 40.0, "the others aren't (%s)" % player.vitals.health)
		check(queen.state == Enemy.State.DIZZY, "then she's out of breath")
	for i in 50:
		var order: Array[int] = queen.order(4)
		for step in range(1, 4):
			var apart := posmod(order[step] - order[step - 1], 6)
			check(apart != 0 and mini(apart, 6 - apart) <= 2, "the next safe place is never far")
	queen.vitals.health = 200.0
	await frames(2)
	check(queen.angry, "furious at half health")
	queen._turn = 1
	queen.state = Enemy.State.CHASE
	queen._cooldown = 0.0
	await ready_player(at(4, 2))
	await until(queen, Enemy.State.OPEN)
	await frames(2)
	check(cuts()[0].steps.size() == 4, "then there's one more")
	queen.take_hit(Hit.new(1000.0))
	await frames(3)
	check(cuts().is_empty() and main.room.enemies.is_empty(), "it all goes with her")


func _test_beetrice() -> void:
	var player := main.player
	await ready_player(at(-8, 1))
	var queen: Node2D = await new_enemy(at(6, 3), "beetrice")
	queen._cooldown = 0.0
	await frames(6)
	check(queen.sprouts.size() == 3 and main.room.enemies.size() == 4, "plants three sprouts")
	queen._cooldown = 1000.0
	queen.vitals.health = 700.0
	await frames(120)
	check(queen.vitals.health == 700.0, "which take a while to grow")
	await frames(100)
	await shot("beetrice_sprouts")
	check(queen.vitals.health > 703.0, "then they heal her (%s)" % queen.vitals.health)
	for sprout: Enemy in queen.sprouts:
		sprout.take_hit(Hit.new(30.0))
	await frames(3)
	var left: float = queen.vitals.health
	await frames(60)
	check(queen.vitals.health == left and main.room.enemies.size() == 1, "until you cut them down")
	# Then she can't plant again for a while, however often she attacks.
	for second in 8:
		queen._cooldown = 0.0
		player.vitals.heal(1000.0)
		await frames(60)
		check(queen.sprouts.is_empty(), "no new sprouts after %d seconds" % (second + 2))
	queen._cooldown = 0.0
	await frames(100)
	queen._cooldown = 0.0
	await frames(4)
	check(queen.sprouts.size() == 3, "until she plants again")
	for sprout: Enemy in queen.sprouts:
		sprout.take_hit(Hit.new(30.0))
	queen._cooldown = 1000.0
	await frames(120)
	# Roots hit whoever stands in a marked row, and nobody in between.
	for inside: bool in [true, false]:
		await ready_player(at(-8, 1))
		queen._send_roots(true)
		await frames(20)
		var roots := roots_shown()
		check(roots.size() == 1, "one set of rows")
		for x in range(-10, 10):
			if roots[0].covers(at(x, 1)) == inside and roots[0].covers(at(x + 0.4, 1)) == inside and roots[0].covers(at(x - 0.4, 1)) == inside:
				player.global_position = at(x, 1)
				break
		if inside:
			await shot("beetrice_rows")
		await frames(20)
		check(player.vitals.health == 100.0, "marks don't hurt")
		await frames(24)
		if inside:
			await shot("beetrice_roots")
		check(player.vitals.health == (80.0 if inside else 100.0), "roots hit %s (%s)" % ["whoever is in a row" if inside else "nobody in between", player.vitals.health])
		await frames(20)
	queen.vitals.health = 200.0
	await frames(2)
	check(queen.angry and "furious" in main.message.text, "furious at half health")
	queen._send_roots(false)
	await frames(2)
	var both := roots_shown()
	check(both.size() == 2 and both[0].covers(at(-8, 1)) != both[1].covers(at(-8, 1)), "then the rows in between follow")
	queen._plant()
	await frames(2)
	queen.take_hit(Hit.new(1000.0))
	await frames(4)
	check(main.room.enemies.is_empty() and roots_shown().is_empty(), "everything goes with her (%d)" % main.room.enemies.size())


func roots_shown() -> Array:
	return get_nodes_in_group("shots").filter(func(node: Node) -> bool: return node.has_method("covers") and not node.is_queued_for_deletion())


func _test_calamari() -> void:
	var player := main.player
	await ready_player(at(-4, 4))
	var captain: Node2D = await new_enemy(at(3, 4), "calamari")
	captain._cooldown = 0.0
	await until(captain, Enemy.State.WINDUP)
	await shot("calamari_aims")
	await until(captain, Enemy.State.CHASE)
	check(get_nodes_in_group("shots").size() == 5, "a fan of ink (%d)" % get_nodes_in_group("shots").size())
	captain._cooldown = 1000.0
	await frames(110)
	check(player.vitals.health == 86.0, "standing still costs 14 (%s)" % player.vitals.health)
	# Standing still, you get pulled in and slammed.
	await ready_player(at(-4, 4))
	captain._cooldown = 0.0
	await until(captain, Enemy.State.WINDUP)
	var from := player.global_position.distance_to(captain.global_position)
	await frames(80)
	await shot("calamari_pull")
	await until(captain, Enemy.State.DIZZY)
	check(player.global_position.distance_to(captain.global_position) < from - 3.0 * TILE, "pulls you in")
	check(player.vitals.health == 72.0, "and slams (%s)" % player.vitals.health)
	var before := lost(captain)
	captain.take_hit(Hit.new(10.0))
	check(is_equal_approx(lost(captain) - before, 15.0), "then he takes extra damage")
	# Walking away beats it.
	await until(captain, Enemy.State.CHASE)
	await ready_player(at(-4, 4))
	captain._turn = 1
	captain._cooldown = 0.0
	captain.global_position = at(1, 4)
	await until(captain, Enemy.State.WINDUP)
	main._clear_shots()
	key(KEY_A, true)
	await until(captain, Enemy.State.DIZZY)
	key(KEY_A, false)
	check(player.vitals.health == 100.0, "walking away beats the pull (%s)" % player.vitals.health)
	captain.vitals.health = 200.0
	await frames(2)
	check(captain._shots() == 7, "more ink when he's furious")
	await clear_enemy()


func _test_baron() -> void:
	var player := main.player
	await ready_player(at(-6, 4))
	var baron: Node2D = await new_enemy(at(4, 4), "baron")
	baron._cooldown = 0.0
	await frames(10)
	check(get_nodes_in_group("shots").size() == 3, "throws three corks (%d)" % get_nodes_in_group("shots").size())
	await shot("baron_corks")
	await frames(60)
	check(player.vitals.health == 87.0, "standing still costs 13 (%s)" % player.vitals.health)
	await ready_player(at(-6, 4))
	await until(baron, Enemy.State.WINDUP)
	await frames(40)
	await shot("baron_aims")
	check(player.vitals.health == 100.0, "the line doesn't hurt")
	await until(baron, Enemy.State.ROLL)
	var way: PackedVector2Array = baron._way.duplicate()
	check(way.size() == 4, "two bounces (%d)" % way.size())
	for corner in way:
		check(absf(corner.x - at(0, 0).x) < 18.5 * TILE and absf(corner.y - at(0, 0).y) < 7.5 * TILE, "the whole way is in the room")
	await until(baron, Enemy.State.DIZZY)
	check(baron.global_position.distance_to(way[3]) < 6.0, "he ends up where the line did (%.1f)" % baron.global_position.distance_to(way[3]))
	check(player.vitals.health <= 78.0, "standing on the line costs 22 (%s)" % player.vitals.health)
	# Off the line, nothing happens. Also the furious kind, with fire.
	baron.vitals.health = 200.0
	await until(baron, Enemy.State.CHASE)
	baron._cooldown = 1000.0
	await ready_player(at(-6, 4))
	baron._turn = 1
	baron._cooldown = 0.0
	await until(baron, Enemy.State.WINDUP)
	await frames(40)  # the line no longer follows you
	way = baron._way.duplicate()
	check(way.size() == 6, "four bounces when he's furious (%d)" % way.size())
	var safest := Vector2.ZERO
	var best := 0.0
	for cell in main.room.floor_cells():
		var spot: Vector2 = main.room.centre_of(cell)
		var nearest := INF
		for i in way.size() - 1:
			nearest = minf(nearest, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, way[i], way[i + 1])))
		if nearest > best:
			best = nearest
			safest = spot
	check(best > 2.0 * TILE, "there's always somewhere to go (%.1f)" % (best / TILE))
	player.global_position = safest
	await until(baron, Enemy.State.DIZZY)
	check(player.vitals.health == 100.0, "off the line, you're safe (%s)" % player.vitals.health)
	await frames(10)
	await shot("baron_dizzy")
	check(get_nodes_in_group("shots").size() >= 3, "burning wine at every bounce")
	baron.take_hit(Hit.new(1000.0))
	await frames(40)
	check(get_nodes_in_group("shots").is_empty(), "it goes out with him")


## What works on others hardly works on them.
func _test_big() -> void:
	for kind: String in ["beetrice", "calamari", "baron", "cobra", "cake_queen"]:
		await ready_player(at(-10, 5))
		var boss := await new_enemy(at(4, 3), kind)
		boss.asleep = 100.0
		var spot := boss.global_position
		var hit := Hit.new(1.0)
		hit.push = Vector2(100, 0)
		hit.weight = 1.0
		boss.take_hit(hit)
		boss.slide(Vector2(500, 0), 1.0, func(_enemy: Node2D) -> void: pass)
		boss.make_tipsy(3.0, {}, Callable())
		boss.stick(1.0)
		await frames(10)
		check(boss.global_position == spot and not boss.is_tipsy() and boss.is_stuck(), kind + " can't be shoved around")
		check(main.boss_bar.visible and main.boss_bar.boss == boss, "has a health bar")
		await frames(15)
		check(not boss.is_stuck(), "honey doesn't hold long")
	await clear_enemy()
	await frames(2)
	check(not main.boss_bar.visible, "the bar goes away")
	var names: Array[String] = []
	for i in 6:
		await tap(KEY_F7)
		names.append(main.message.text)
	check(names[0] == "Now fighting: Beetrice." and names[2] == "Now fighting: Baron Barrel." and names[3] == "Now fighting: Chili Cobra." and names[4] == "Now fighting: Queen Gateau." and names[5] == "Now fighting: The Critic.", "F7 brings them (%s)" % [names])
	await clear_enemy()
	main._clear_shots()


func _test_practice_turns() -> void:
	await clear_enemy()
	await ready_player(at(-10, 3))
	main.room._practice_turn = 0
	var seen: Array[String] = []
	for i in 26:
		await tap(KEY_F6)
		seen.append(main.message.text.trim_prefix("Now fighting: ").trim_suffix("."))
	check(seen == ["Tomato", "Onion", "Crab", "Popcorn", "Pea Pod", "Garlic", "Egg", "Clam", "Carrot", "Chili", "Rat", "Lemon", "Kettle", "Pufferfish", "Honey", "Dough", "Cactus", "Scarab", "Scorpion", "Vulture", "Twister", "Gingerbread", "Donut", "Cupcake", "Croissant", "Macaron"], "F6 goes through every kind (%s)" % [seen])
	for i in 6:
		await tap(KEY_F6)
	check(main.room.enemies.size() == 2, "garlic brings someone to protect")
	main.player.vitals.heal(1000.0)


func _test_debug_text() -> void:
	await tap(KEY_F1)
	check(DebugLabel.shown and (main.player.get_node("DebugLabel") as CanvasLayer).visible, "F1 shows debug text")
	await tap(KEY_F1)
	check(not DebugLabel.shown, "F1 hides it again")
	main.player.vitals.heal(1000.0)
