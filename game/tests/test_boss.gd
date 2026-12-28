extends "res://tests/scene_test.gd"
## The Critic: the way in, every attack and how to dodge it, dishes sent back, winning and losing.
## Must print BOSS OK.

const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Critic := preload("res://scripts/game/critic.gd")
var SAVE := "user://test_boss_save_%d.json" % OS.get_process_id()
const MEAL := {"main_dish/protein/0": "egg:3", "main_dish/spice/0": "chili:3", "appetizer/spice/0": "salt:3", "side/spice/0": "pepper:3"}

var critic: Critic


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	await _test_door()
	await _test_fork()
	await _test_knife()
	await _test_spit()
	await _test_slam()
	await _test_pictures()
	await _test_send_back()
	await _test_guard()
	await _test_furious()
	await _test_losing()
	await _test_quitting()
	await _test_winning()
	DirAccess.remove_absolute(SAVE)
	finish("BOSS")


func at_door() -> void:
	main.player.position = at(0, -7.5)
	await frames(2)


func enter() -> void:
	await at_door()
	await tap(KEY_E)
	await frames(25)
	critic = main.room.enemies[0]


## Stops him from doing anything by himself, and puts everything back.
func calm(spot: Vector2) -> void:
	critic.asleep = 0.0
	critic.state = Enemy.State.CHASE
	critic._cooldown = 1000.0
	critic._steps.clear()
	main._clear_shots()
	main.player.global_position = spot
	main.player._hurt_safe = 0.0
	main.player.vitals.heal(1000.0)
	await frames(2)


func _test_door() -> void:
	await at_door()
	check("Critic" in main.prompt.text, "the door says who is behind it (%s)" % main.prompt.text)
	await tap(KEY_E)
	check("hungry" in main.message.text and main.room.info.kind == FloorPlan.Kind.KITCHEN, "without a meal it asks first")
	await tap(KEY_E)
	await frames(25)
	check(main.room.info.kind == FloorPlan.Kind.BOSS and main.run.in_dungeon, "and then lets you in")
	main.run.in_dungeon = false
	main.go_to_kitchen("")
	await frames(3)
	await eat(MEAL)
	await enter()
	check(main.room.info.kind == FloorPlan.Kind.BOSS and main.room.enemies.size() == 1, "with a meal it doesn't ask")
	check(main.boss_bar.visible and "The Critic" in main.message.text and critic.vitals.max_health == 5000.0, "there he is")
	check(main.player.global_position.y > at(0, 5).y and main.room.info.doors.is_empty(), "you start far away, and there is no way back")
	check(main.room.usable_nearby() == null and not main.room.is_at_way_out(), "no way out yet")
	await frames(20)
	await shot("critic_room")


func _test_fork() -> void:
	var player := main.player
	await calm(at(0, 3))
	critic._turn = 0
	critic._cooldown = 0.0
	await frames(30)
	await shot("critic_fork")
	check(get_nodes_in_group("shots").size() == 3 and player.vitals.health == player.vitals.max_health, "three prongs, shown first")
	await frames(30)
	check(player.vitals.max_health - player.vitals.health == 26.0, "standing still costs 26 (%s)" % (player.vitals.max_health - player.vitals.health))
	await calm(at(0, 3))
	critic._turn = 0
	critic._cooldown = 0.0
	await frames(3)
	player.global_position += Vector2(1.3 * TILE, 0)
	await frames(60)
	check(player.vitals.health == player.vitals.max_health, "between the prongs is safe")


func _test_knife() -> void:
	var player := main.player
	await calm(at(0, 3))
	critic._turn = 1
	critic._cooldown = 0.0
	await frames(40)
	await shot("critic_knife")
	check(get_nodes_in_group("shots").all(func(piece: Node2D) -> bool: return piece.z_index > main.room._art.z_index), "the floor never hides a warning")
	await frames(10)
	check(player.vitals.max_health - player.vitals.health == 26.0, "the knife comes down where you were")
	await calm(at(-9, 2))
	critic._turn = 1
	critic._cooldown = 0.0
	# Every cut goes through where you were, so step out of each, on the side you're already on.
	for i in 90:
		for piece in get_nodes_in_group("shots"):
			if piece.covers(player.global_position):
				var side: Vector2 = Vector2.DOWN.rotated(piece.rotation)
				var off: float = piece.to_local(player.global_position).y
				if absf(off) < 1.0:
					off = side.dot(at(0, 2) - player.global_position)
				player.global_position += side * 3.2 * (1.0 if off >= 0.0 else -1.0)  # walking speed
				break
		await frames(1)
	check(player.vitals.health == player.vitals.max_health, "walking out of every cut works (%s)" % player.vitals.health)


func _test_spit() -> void:
	await calm(at(0, 5))
	critic._turn = 3
	critic._cooldown = 0.0
	await frames(3)
	check(get_nodes_in_group("shots").size() == 18, "a ring of wine (%d)" % get_nodes_in_group("shots").size())
	await frames(55)
	await shot("critic_spit")
	check(get_nodes_in_group("shots").size() > 36, "in three waves (%d)" % get_nodes_in_group("shots").size())


func _test_slam() -> void:
	var player := main.player
	await calm(critic.global_position + Vector2(0, 60))
	critic._cooldown = 0.0
	await frames(30)
	await shot("critic_slam")
	check(player.vitals.health == player.vitals.max_health and critic.marker.radius > 100.0, "sitting on his lap makes him slam the table")
	await frames(25)
	check(player.vitals.max_health - player.vitals.health == 26.0, "which costs 26")
	await frames(10)
	critic._cooldown = 0.0
	await frames(3)
	check(critic.marker.radius == 0.0, "but never twice in a row")
	await calm(critic.global_position + Vector2(0, 60))
	critic._slammed = false
	critic._cooldown = 0.0
	await frames(3)
	player.global_position += Vector2(0, 110)
	await frames(60)
	check(player.vitals.health == player.vitals.max_health, "stepping back is enough")


func _test_send_back() -> void:
	var player := main.player
	var cooking := main.run.cooking
	await calm(at(0, 5))
	var before := {}
	for stat: String in Data.balance.player.stats:
		before[stat] = main.run.stat(stat)
	critic._turn = 2
	critic._cooldown = 0.0
	await frames(30)
	await shot("critic_plate")
	check(critic.plates.size() == 1 and cooking.sent_back.size() == 1, "sends back one dish")
	var dish: String = cooking.sent_back[0]
	check(Data.dish_name(dish) in main.message.text and main.pack.text().count("SENT BACK") == 1, "and says which (%s)" % main.message.text)
	check(cooking.flavors(dish).is_empty() and cooking.effects(dish).is_empty() and dish not in cooking.served_dishes(), "which does nothing now")
	critic.plates[0].take_hit(Hit.new(1000.0))
	await frames(2)
	check(cooking.sent_back.is_empty() and critic.plates.is_empty(), "smashing the plate gets it back")
	for stat: String in before:
		check(is_equal_approx(main.run.stat(stat), before[stat]), stat + " is back as well")
	check(critic.state == Enemy.State.DIZZY, "and he's lost for words")
	check("shock" in await rows_shown(1), "which blows the lid off his head")
	var had := lost(critic)
	critic.take_hit(Hit.new(10.0))
	check(is_equal_approx(lost(critic) - had, 15.0), "so he takes extra damage")
	# Every dish by itself, and none of it may heal you.
	await calm(at(0, 5))
	player.vitals.health = 40.0
	for each: String in ["main_dish", "appetizer", "side"]:
		cooking.send_back(each)
		check(cooking.served_dishes().size() == 2 and player.vitals.max_health == main.run.stat("max_health"), each + " can go back")
		if each == "side":
			check(main.run.stat("move_speed") < before.move_speed, "without the side you're slower")
		cooking.serve_again(each)
	check(player.vitals.health == 40.0, "and getting it back heals nothing (%s)" % player.vitals.health)
	# With a plate still there he does something else instead.
	critic._send_back()
	critic._turn = 2
	critic._state_left = 0.0
	await frames(2)
	critic._cooldown = 0.0
	await frames(4)
	check(critic.plates.size() == 1, "one round of plates at a time")
	critic.plates[0].take_hit(Hit.new(1000.0))
	await frames(2)


func _test_guard() -> void:
	await calm(at(0, 5))
	critic.vitals.health = 3900.0
	critic.take_hit(Hit.new(3000.0))
	await frames(2)
	check(critic.guarded and critic.vitals.health == 3750.0 and critic.plates.size() == 1, "even a huge hit stops at three quarters (%s)" % critic.vitals.health)
	critic.take_hit(Hit.new(500.0, ["fire"] as Array[String]))
	await frames(40)
	check(critic.vitals.health == 3750.0 and "Nothing hurts him" in main.message.text, "then nothing hurts him")
	await calm(at(0, 5))
	critic.plates[0].take_hit(Hit.new(1000.0))
	critic.take_hit(Hit.new(100.0))
	check(not critic.guarded and critic.vitals.health == 3600.0, "until the plate is smashed (%s)" % critic.vitals.health)


func _test_furious() -> void:
	await calm(at(0, 5))
	critic.vitals.health = 2450.0
	await frames(20)
	check(critic.angry and critic.vitals.health == 2500.0, "half his health gone makes him furious")
	await shot("critic_furious")
	check(critic.plates.size() == 2 and main.run.cooking.sent_back.size() == 2, "two dishes go back at once")
	critic.plates[0].take_hit(Hit.new(1000.0))
	await frames(2)
	check(critic.state != Enemy.State.DIZZY and main.run.cooking.sent_back.size() == 1, "one plate isn't enough")
	critic.plates[0].take_hit(Hit.new(1000.0))
	await frames(2)
	check(critic.state == Enemy.State.DIZZY, "both are")


## Which rows of his sheet he shows in this time.
func rows_shown(count: int) -> Array[String]:
	var shown: Array[String] = []
	for i in count:
		var row: String = Critic.ROWS[critic.sprite.frame / Critic.PICTURES]
		if row not in shown:
			shown.append(row)
		await frames(1)
	return shown


## Each attack has its own movement, which comes down when the attack does.
func _test_pictures() -> void:
	var was: Array = [critic.angry, critic.guarded]
	critic.angry = false
	critic.guarded = false
	await calm(at(0, 3))
	await frames(90)
	check(await rows_shown(5) == (["idle"] as Array[String]), "he just sits there between attacks")
	var blows := {"fork": [critic._stab, critic._stats.fork_windup], "knife": [critic._cut, critic._stats.cut_windup], "slam": [critic._ready_slam, critic._stats.slam_windup]}
	for row: String in blows:
		await calm(at(0, 3))
		blows[row][0].call()
		var windup := roundi(blows[row][1] * 60.0)
		await frames(windup - 4)
		var before := critic.sprite.frame - Critic.ROWS.find(row) * Critic.PICTURES
		await frames(8)
		var after := critic.sprite.frame - Critic.ROWS.find(row) * Critic.PICTURES
		check(before >= 0 and before < 4 and after >= 4 and after < 8, "his %s comes down when it lands (%d, %d)" % [row, before, after])
		await calm(at(0, 3))
		await frames(60)
	critic._spit()
	check("wine" in await rows_shown(5), "he spits with his mouth open")
	await calm(at(0, 3))
	await frames(40)
	critic.guarded = true
	check("lid" in await rows_shown(20), "his lid closes when nothing hurts him")
	critic.guarded = false
	await frames(20)
	critic.angry = true
	check("fume" in await rows_shown(5), "and he fumes when he's furious")
	critic.angry = was[0]
	critic.guarded = was[1]


func _test_losing() -> void:
	await calm(at(0, 5))
	await frames(2)
	var stock: Dictionary = main.run.cooking.stock.duplicate()
	main.player.vitals.health = 1.0
	main.player.take_hit(Hit.new(1000.0))
	await frames(120)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and "Zero stars" in main.message.text and "50%" in main.message.text, "losing says how close it was (%s)" % main.message.text)
	check(main.run.cooking.stock == stock and main.run.cooking.meal.is_empty() and main.run.cooking.sent_back.is_empty(), "and only costs the meal")
	check(main.run.critic_wins == 0 and not main.plan.rooms.has(FloorPlan.BOSS_CELL), "he's still there")


func _test_quitting() -> void:
	await eat(MEAL)
	await enter()
	main.free()
	await start_game(SAVE)
	check(main.run.cooking.meal.is_empty() and main.run.critic_wins == 0, "quitting during the fight loses the meal")


func _test_winning() -> void:
	await eat(MEAL)
	await enter()
	await calm(at(0, 5))
	critic._send_back()
	critic._spit()
	await frames(2)
	critic.take_hit(Hit.new(100000.0))
	await frames(3)
	check(main.room.enemies.is_empty() and main.room.info.cleared and main.run.cooking.sent_back.is_empty(), "beating him breaks his plates too")
	check(get_nodes_in_group("shots").is_empty(), "and nothing can hit you anymore")
	check(main.run.critic_wins == 1 and "no notes" in main.message.text and "wakes up" in main.message.text, "it counts (%s)" % main.message.text)
	var drops := main.room.get_children().filter(func(node: Node) -> bool: return "item" in node)
	check(drops.size() == 6 and drops.all(func(drop: Node) -> bool: return drop.item.ends_with(":3")), "six Prime ingredients (%d)" % drops.size())
	await frames(20)
	await shot("critic_beaten")
	for drop in drops:
		main.player.global_position = drop.global_position
		await frames(3)
	check(main.run.bag_size() == 6, "to pick up (%d)" % main.run.bag_size())
	main.player.global_position = at(0, 0)
	await frames(2)
	check("leave" in main.prompt.text, "a way out opens")
	await take_way_out()
	await frames(3)
	check(main.room.info.kind == FloorPlan.Kind.KITCHEN and main.run.bag.is_empty() and not main.run.in_dungeon, "back home with all of it")
	main.free()
	await start_game(SAVE)
	check(main.run.critic_wins == 1, "it's saved")
	await at_door()
	check("again" in main.prompt.text, "and he can be fought again")
