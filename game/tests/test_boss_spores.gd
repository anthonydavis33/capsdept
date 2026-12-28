extends "res://tests/scene_test.gd"
## Boss Spores: planting one, what every modifier does to the Critic, how to dodge it, and what he
## leaves. Also the two best rare ingredients. Must print BOSS SPORES OK.

const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Room := preload("res://scripts/game/room.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Critic := preload("res://scripts/game/critic.gd")
var SAVE := "user://test_boss_spores_save_%d.json" % OS.get_process_id()
const MEAL := {"main_dish/protein/0": "egg:3", "main_dish/spice/0": "chili:3", "appetizer/spice/0": "salt:3", "side/spice/0": "pepper:3"}

var critic: Critic


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	await _test_planting()
	await _test_level_5()
	await _test_impatient()
	await _test_picky()
	await _test_crosscut()
	await _test_vintage()
	await _test_flambe()
	await _test_company()
	await _test_level_10()
	await _test_losing()
	await _test_steak()
	await _test_cinnamon()
	DirAccess.remove_absolute(SAVE)
	finish("BOSS SPORES")


func labels(node: Node) -> String:
	var text := ""
	for child in node.get_children():
		text += (child.text + "\n" if child is Label or child is Button else "") + labels(child)
	return text


func click_on(control: Control) -> void:
	await point_at(control.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)


## In front of a Critic with that Spore, who does nothing by himself.
func face(level: int, mods: Array) -> void:
	main.run.in_dungeon = false
	main.run.bag.clear()
	main.run.spore_bag.clear()
	main.go_to_kitchen("")
	await frames(2)
	await eat(MEAL)
	main.run.planted_boss = {"level": level, "mods": mods, "boss": true}
	main._face_boss()
	await frames(25)
	critic = main.room.enemies[-1]
	await calm(at(0, 3))


func calm(spot: Vector2) -> void:
	for enemy in main.room.enemies:
		enemy.asleep = 1000.0
	critic.asleep = 0.0
	critic.state = Enemy.State.CHASE
	critic._cooldown = 1000.0
	critic._steps.clear()
	main._clear_shots()
	main.player.global_position = spot
	main.player._hurt_safe = 0.0
	main.player.vitals.heal(1000.0)
	await frames(2)


func attack(turn: int) -> void:
	critic._turn = turn
	critic._cooldown = 0.0
	await frames(3)


func hurt() -> float:
	return main.player.vitals.max_health - main.player.vitals.health


func drops() -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return "item" in node).map(func(node: Node) -> String: return node.item)


func spores_here() -> Array:
	return main.room.get_children().filter(func(node: Node) -> bool: return "spore" in node and not node.is_queued_for_deletion()).map(func(node: Node) -> Dictionary: return node.spore)


## Everyone in the room, however many plates that takes.
func win() -> void:
	for i in 60:
		if main.room.enemies.is_empty():
			break
		main.player._hurt_safe = 1.0
		for enemy: Enemy in main.room.enemies.duplicate():
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
				enemy.take_hit(Hit.new(1000000.0))
		await frames(2)
	await frames(3)


func _test_planting() -> void:
	var run := main.run
	var menu := main.mycelium_menu
	run.critic_wins = 1
	run.spores.assign([{"level": 5, "mods": ["picky", "crosscut", "company"], "boss": true}, {"level": 2, "mods": ["twin"]}, {"level": 7, "mods": ["famine", "crowded"]}])
	main.go_to_kitchen("")
	await frames(2)
	main.player.global_position = main.room.get_node("Mycelium").global_position + Vector2(0, 34)
	await frames(2)
	await tap(KEY_E)
	check("Level 7" in menu.spore_list.get_child(0).text and "Boss Spore" in menu.spore_list.get_child(2).text, "boss Spores come last")
	check("above level 5" in labels(menu.spore_list), "it says how to get further")
	var plan := main.plan
	await click_on(menu.spore_list.get_child(2))
	check(run.planted_boss.level == 5 and run.planted.is_empty(), "a click plants it")
	var text := labels(menu.planted_box)
	check("30% more health" in text and "one more dish" in text and "???" in text and not "Company" in text, "with what it does, except the secret (%s)" % text)
	await click_on(menu.spore_list.get_child(0))
	check(run.planted.level == 7 and run.planted_boss.level == 5, "next to one for the dungeon")
	await shot("menu_both")
	await click_on(menu.planted_box.get_children().filter(func(node: Node) -> bool: return node is Button)[0])
	check(run.planted.is_empty() and run.planted_boss.level == 5, "each can be dug up")
	await tap(KEY_ESCAPE)
	check(main.plan == plan and "big door" in main.message.text and "Planted: Level 5 Prime Boss Spore" in main.pack.text(), "the dungeon stays the same (%s)" % main.message.text)
	await frames(20)
	await shot("roots_to_door")
	main.player.position = at(0, -7.5)
	await frames(2)
	check("level 5 Critic" in main.prompt.text, "the door knows (%s)" % main.prompt.text)
	# Going into the dungeon keeps it.
	main.player.position = main.room.position + Vector2(-18, 0) * TILE
	key(KEY_A, true)
	await frames(40)
	key(KEY_A, false)
	check(run.in_dungeon and not run.planted_boss.is_empty(), "a dungeon run doesn't use it")
	main.free()
	await start_game(SAVE)
	check(main.run.spores.size() == 3, "it's saved (%d)" % main.run.spores.size())
	main.run.spores.clear()


func _test_level_5() -> void:
	await face(5, ["impatient", "crosscut", "vintage"])
	check(critic.vitals.max_health == 6500.0 and critic._damage == 29.0 and not critic.angry, "level 5: more health and damage (%s)" % critic.vitals.max_health)
	check("The ??? was Vintage!" in main.message.text and "Level 5: Impatient, Crosscut, Vintage" in main.pack.text(), "tells the secret (%s)" % main.message.text)
	check(main.run.planted_boss.is_empty(), "and is used up")
	critic.vitals.health = 1.0
	critic._passed = 3
	await win()
	var items := drops()
	check(items.size() == 13 and items.all(func(item: String) -> bool: return item.ends_with(":3")), "6 for him, 2 for the level, 4 for modifiers and 1 rare (%d)" % items.size())
	check(items.filter(func(item: String) -> bool: return item.get_slice(":", 0) in Data.rare()).size() == 1, "just one rare")
	check(spores_here().size() == 1 and spores_here()[0].level == 6 and not Spore.is_boss(spores_here()[0]), "and the first level 6 Spore (%s)" % [spores_here()])
	check(main.run.boss_level == 5 and "Levels 6 to 10 are open" in main.message.text, "which opens the rest (%s)" % main.message.text)
	check(main.room.get_children().filter(func(node: Node) -> bool: return node is Room.WeaponDrop).size() == 1, "and a weapon")
	await frames(20)
	await shot("boss_spore_reward")
	var spots := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node or "spore" in node or node is Room.WeaponDrop).map(func(node: Node) -> Vector2i: return main.room.cell_at(node.global_position))
	check(spots.all(func(spot: Vector2i) -> bool: return spots.count(spot) == 1 and not main.room.is_solid(spot) and not main.room.is_door(spot)), "each within reach, on its own tile")
	main.free()
	await start_game(SAVE)
	check(main.run.boss_level == 5, "saved right away")


func _test_impatient() -> void:
	await face(1, ["impatient"])
	critic._cooldown = 1.0
	await frames(31)
	check(critic.state != Enemy.State.CHASE, "rests half as long")
	await face(1, ["picky"])
	critic._cooldown = 1.0
	await frames(31)
	check(critic.state == Enemy.State.CHASE, "the others rest as always")


func _test_picky() -> void:
	await face(1, ["picky"])
	await attack(2)
	await frames(30)
	await shot("mod_picky")
	check(critic.plates.size() == 2, "two dishes at once (%s)" % main.message.text)
	for plate: Enemy in critic.plates.duplicate():
		plate.take_hit(Hit.new(1000.0))
	await frames(2)
	critic.angry = true
	await calm(at(0, 3))
	await attack(2)
	check(critic.plates.size() == 3 and main.message.text.count(" and ") == 1, "three when furious (%s)" % main.message.text)
	critic._passed = 3
	await win()
	check(spores_here().size() == 2, "and one more Spore")


## Walks the shortest straight way that is out of every lane when that one lands, at normal speed.
func walk_out(seconds: float) -> void:
	for i in int(seconds * 60):
		var lanes := get_nodes_in_group("shots").filter(func(node: Node) -> bool: return node.has_method("covers") and not node._landed)
		main.player.global_position += _step_out(lanes)
		await frames(1)


func _step_out(lanes: Array) -> Vector2:
	var here := main.player.global_position
	for steps in 50:
		for turn in 32:
			var step := Vector2.from_angle(TAU * turn / 32.0) * 3.2
			var last := here + step * steps - at(0, 0)
			if absf(last.x) > 17.0 * TILE or last.y < -7.0 * TILE or last.y > 9.0 * TILE:  # a body can't get closer to the walls
				continue
			# A frame early or late must be fine too.
			if lanes.all(func(lane: Node) -> bool:
				var lands := int((lane._seconds - lane._time) * 60.0)
				return [lands - 1, lands, lands + 1].all(func(frame: int) -> bool: return not lane.covers(here + step * clampi(frame, 0, steps)))):
				return step if steps > 0 else Vector2.ZERO
	return Vector2.ZERO


func _test_crosscut() -> void:
	await face(1, ["crosscut"])
	for i in 12:
		critic.angry = i >= 6  # three times in a row
		await calm([at(-7, 1), at(0, 4), at(12, 6)][i % 3])
		await attack(1)
		check(get_nodes_in_group("shots").size() == 2, "two cuts at once")
		if i == 0:
			await frames(25)
			await shot("mod_crosscut")
			await calm(at(-7, 1))
			await attack(1)
		await walk_out(2.2)
		check(hurt() == 0.0, "walking out between them works (%s, %d)" % [hurt(), i])


func _test_vintage() -> void:
	await face(1, ["vintage"])
	await attack(0)
	await frames(50)
	await shot("mod_vintage")
	check(get_nodes_in_group("shots").filter(func(node: Node) -> bool: return not node.has_method("covers")).size() == 18, "wine follows the fork")


func _test_flambe() -> void:
	await face(1, ["flambe"])
	main.player._hurt_safe = 100.0
	await attack(0)
	await frames(90)
	await shot("mod_flambe")
	check(get_nodes_in_group("shots").size() == 3 and hurt() == 0.0, "the prongs stay as fire")
	main.player._hurt_safe = 0.0
	await frames(2)
	check(hurt() == 10.0, "which burns (%s)" % hurt())
	main.player.global_position += Vector2(1.3 * TILE, 0)
	main.player._hurt_safe = 0.0
	main.player.vitals.heal(1000.0)
	await frames(40)
	check(hurt() == 0.0, "but not in between")
	await frames(90)
	check(get_nodes_in_group("shots").is_empty(), "and goes out")
	# His knife leaves none.
	await calm(at(0, 3))
	await attack(1)
	await frames(120)
	check(get_nodes_in_group("shots").is_empty(), "only the fork")


func _test_company() -> void:
	await face(3, ["company"])
	check(main.room.enemies.size() == 2 and "He brought %s!" % main.room.enemies[0]._stats.name in main.message.text, "a miniboss comes along (%s)" % main.message.text)
	var friend := main.room.enemies[0]
	check(absf(friend.vitals.max_health - friend._stats.stats.max_health * 1.15 * 0.6) <= 0.51, "weaker than usual (%s)" % friend.vitals.max_health)
	check(main.boss_bar.bosses.size() == 2 and main.boss_bar.boss == critic, "both have a bar")
	await shot("mod_company")
	var its_own: String = friend._stats.ingredient
	friend.take_hit(Hit.new(100000.0))
	await frames(3)
	check(not main.room.info.cleared and drops().any(func(item: String) -> bool: return item.begins_with(its_own)), "it leaves its ingredient, and the fight goes on")
	critic._passed = 3
	await win()
	check(main.room.info.cleared, "until he's beaten too")
	# The other way round.
	await face(3, ["company"])
	critic._passed = 3
	critic.take_hit(Hit.new(1000000.0))
	await frames(3)
	check(not main.room.info.cleared and not main.room.is_at_way_out(), "the miniboss fights on without him")
	await win()
	check(main.room.info.cleared, "and then it's over")


func _test_level_10() -> void:
	await face(10, ["picky", "flambe", "company"])
	check(critic.vitals.max_health == 10700.0 and critic._damage == 31.0, "level 10 (%s)" % critic.vitals.max_health)
	check(critic.angry and main.room.enemies[0].angry, "everyone is furious from the start")
	critic._passed = 3
	await win()
	var rare := drops().filter(func(item: String) -> bool: return item.get_slice(":", 0) in Data.rare() and item.ends_with(":3"))
	check(rare.size() >= 3, "three rare ones (%s)" % [rare])
	check(spores_here().all(func(spore: Dictionary) -> bool: return spore.level == 10) and "nothing harder" in main.message.text, "that's the top (%s)" % main.message.text)


func _test_losing() -> void:
	await face(5, ["picky"])
	var before: int = main.run.spores.size()
	main.player.vitals.kill()
	await frames(120)
	check("Zero stars" in main.message.text and "100%" in main.message.text and main.run.spores.size() == before and main.run.planted_boss.is_empty(), "losing uses the Spore up")
	check(main.plan.boss_spore.is_empty(), "and the next one is regular")


func _test_steak() -> void:
	main.run.cooking.clear_meal()
	await eat({"main_dish/protein/0": "steak:3"})
	main._start_plan(FloorPlan.kitchen(), FloorPlan.PRACTICE_CELL)
	await frames(3)
	var player := main.player
	var enemy := still_enemy(at(4, 3))
	enemy.vitals.health = enemy.vitals.max_health * 0.2
	player.deal(Hit.new(1.0), enemy)
	check(not enemy.vitals.is_dead(), "above 16% it lives")
	enemy.vitals.health = enemy.vitals.max_health * 0.15
	player.deal(Hit.new(0.0), enemy)
	check(not enemy.vitals.is_dead(), "a push finishes nobody")
	player.deal(Hit.new(1.0), enemy)
	check(enemy.vitals.is_dead(), "below it's finished")
	await frames(3)
	for kind: String in ["calamari", "critic"]:
		var boss: Enemy = main.room.spawn_enemy(kind, Vector2(100, 0), 1.0)
		boss.asleep = 100.0
		if kind == "critic":
			boss._passed = 3
		boss.vitals.health = boss.vitals.max_health * 0.1
		player.deal(Hit.new(1.0), boss)
		check(not boss.vitals.is_dead(), kind + " lives at 10%")
		boss.vitals.health = boss.vitals.max_health * 0.07
		player.deal(Hit.new(1.0), boss)
		check(boss.vitals.is_dead() == (kind == "calamari"), kind + " at 7%")
		boss.queue_free()
	await frames(3)


func _test_cinnamon() -> void:
	main.run.cooking.clear_meal()
	await eat({"main_dish/spice/0": "cinnamon:3"})
	main.run.start()
	main.player.start_room()
	var player := main.player
	player._hurt_safe = 0.0
	player.vitals.health = 1.0
	player.take_hit(Hit.new(1000.0))
	check(player.vitals.health == 50.0 and not player.vitals.is_dead() and "cinnamon" in main.message.text, "back up with 50 (%s)" % player.vitals.health)
	player.take_hit(Hit.new(1000.0))
	check(player.vitals.health == 50.0, "safe for a moment")
	player.start_room()
	player._hurt_safe = 0.0
	player.vitals.health = 1.0
	player.take_hit(Hit.new(1000.0))
	check(player.vitals.is_dead(), "once per run, not per room")
	await frames(120)
	check(not main.run.second_wind_used, "and ready again for the next")
