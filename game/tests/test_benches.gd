extends "res://tests/scene_test.gd"
## The five stations: every minigame played well, badly and by hammering the button, with real keys.
## Run with: godot --headless --fixed-fps 60 --path . --script res://tests/test_benches.gd

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Feel := preload("res://scripts/game/feel.gd")
const FOOD := {"main_dish": {"main_dish/spice/0": "garlic:2", "main_dish/protein/0": "egg:2"}, "appetizer": {"appetizer/spice/0": "garlic:2"},
	"dessert": {"dessert/garnish/0": "pepper:2"}, "side": {"side/spice/0": "chili:2"}, "drink": {"drink/flavor/0": "chili:2"}}
const NODES := {"main_dish": "Grill", "appetizer": "CuttingBoard", "dessert": "CakeStand", "side": "Wok", "drink": "Tap"}
const SAVE := "user://test_benches.json"

var _down := {}


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await start_game(SAVE)
	Feel.on = shots != ""
	await _test_finding()
	for dish: String in NODES:
		await _test_bench(dish)
	await _test_hearth()
	DirAccess.remove_absolute(SAVE)
	finish("BENCHES")


func _hold(code: Key, on: bool) -> void:
	if _down.get(code, false) != on:
		_down[code] = on
		key(code, on)


func _let_go() -> void:
	for code: Key in _down:
		_hold(code, false)


## What someone would do who is always right on time.
func _play_well(dish: String) -> void:
	var game: Variant = main.bench_menu.game
	match dish:
		"main_dish":
			var piece: Dictionary = game.next_piece()
			_hold(KEY_SPACE, not piece.is_empty() and absf(game.time - piece.due[piece.side]) < 0.02 and game.time > 0.1)
		"appetizer":
			_hold(KEY_SPACE, game.pieces.any(func(piece: Dictionary) -> bool: return piece.cut < 0.0 and absf(game.time - piece.due) < 0.02))
		"dessert":
			_hold(KEY_SPACE, game.falling < 0.0 and game._waited > 0.3 and absf(game.x - game.below()) < 9.0)
		"side":
			var piece: Dictionary = game.next_piece()
			var off: float = 0.0 if piece.is_empty() else piece.to - game.x
			_hold(KEY_D, off > 15.0)
			_hold(KEY_A, off < -15.0)
		"drink":
			if game.scores.size() < game.steps:
				var glass: Dictionary = game.glasses[game.scores.size()]
				_hold(KEY_SPACE, game.settling < 0.0 and game._waited > 0.2 and game.will_be(glass) < glass.goal - 0.015)


## Plays what is on the screen until it's over. Returns whether it ended.
func _play(dish: String, how: String) -> bool:
	for i in 60 * 25:
		if not main.bench_menu.is_playing():
			_let_go()
			return true
		if how == "well":
			_play_well(dish)
		elif how == "hammer":
			_hold(KEY_SPACE, i % 8 < 4)
		if how == "well" and i == 170:
			await shot("bench_" + dish)
		await frames(1)
	_let_go()
	return false


func _press(button_to_press: Button) -> void:
	await frames(3)
	await point_at(button_to_press.get_global_rect().get_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)


func _fill(dish: String) -> void:
	for slot: String in FOOD[dish]:
		main.run.cooking.add(FOOD[dish][slot])
		check(main.run.cooking.place(FOOD[dish][slot], slot), slot)


func _test_finding() -> void:
	check(main.room.get_node_or_null("Grill") == null, "no stations at first")
	var c := main.run.cooking
	for spore: Dictionary in [{}, {"level": 1, "mods": ["twin"]}]:
		main.run.planted = spore
		main.go_to_kitchen("")
		var lair: Vector2i = main.plan.dungeon_cells().filter(func(cell: Vector2i) -> bool: return main.plan.rooms[cell].kind == FloorPlan.Kind.MINIBOSS)[0]
		main._start_run()
		main.room.info = main.plan.rooms[lair]
		main._on_room_cleared()
		if spore.is_empty():
			check(c.benches.is_empty(), "not from a regular dungeon")
		else:
			check(c.benches.size() == 2 and "drags something home" in main.message.text, "a miniboss from a Spore leaves its station, and twins two (%s)" % main.message.text)
			var saved := RunState.new()
			SaveFile.restore(saved, SAVE)
			check(saved.cooking.benches == c.benches, "saved at once")
		main.run.use_spore()
		main.run.in_dungeon = false
	c.benches.assign(Data.benches.benches.keys())
	main.go_to_kitchen("")
	await frames(3)
	check(NODES.values().all(func(node: String) -> bool: return main.room.get_node_or_null(node) != null), "all five in the kitchen")
	await shot("bench_kitchen")


func _test_bench(dish: String) -> void:
	var c := main.run.cooking
	var menu := main.bench_menu
	main.player.global_position = main.room.get_node(NODES[dish]).global_position + Vector2(0, 28)
	await frames(4)
	check(Data.benches.benches[dish].name in main.prompt.text and "practice" in main.prompt.text, "%s: practice without a dish (%s)" % [dish, main.prompt.text])
	await tap(KEY_E)
	check(menu.visible and paused and not menu.start_button.visible, "E opens it")
	await _press(menu.practice_button)
	check(await _play(dish, "nothing"), "%s ends by itself" % dish)
	check("Plain" in menu._headline.text and not c.cooked.has(dish), "%s: doing nothing is Plain (%s)" % [dish, menu._headline.text])
	if dish != "side":
		await _press(menu.practice_button)
		await _play(dish, "hammer")
		check("Plain" in menu._headline.text or "Good" in menu._headline.text, "%s: hammering doesn't get you far (%s)" % [dish, menu._headline.text])
	await tap(KEY_ESCAPE)
	check(not menu.visible and not paused, "Esc leaves")
	_fill(dish)
	await frames(2)
	check("cook your" in main.prompt.text, "now it's for real (%s)" % main.prompt.text)
	await tap(KEY_E)
	await shot("bench_start")
	await _press(menu.start_button)
	check(menu.is_real and c.cooked.get(dish, -1) == 0, "starting it counts")
	await tap(KEY_E)
	check(menu.visible, "E doesn't leave in the middle")
	await _play(dish, "well")
	check(c.cooked.get(dish, -1) == 3 and "Perfect" in menu._headline.text, "%s: played well is Perfect (%s)" % [dish, menu._headline.text])
	check(not menu.start_button.visible, "once")
	await shot("bench_done")
	var saved := RunState.new()
	SaveFile.restore(saved, SAVE)
	check(saved.cooking.cooked.get(dish, -1) == 3, "and saved")
	await tap(KEY_E)
	check(not menu.visible, "E leaves when it's over")


func _test_hearth() -> void:
	var c := main.run.cooking
	await toggle_station()
	await frames(3)
	check(main.station.bench_buttons.values().all(func(one: Button) -> bool: return one.visible and "Perfect" in one.text), "the hearth shows how well each is cooked")
	await shot("bench_hearth")
	await _press(main.station.bench_buttons.drink)
	check(c.cooked.has("drink"), "it asks first")
	await _press(main.station.bench_buttons.drink)
	check(not c.cooked.has("drink") and not main.station.bench_buttons.drink.visible, "a dish can be thrown out")
	_fill("drink")
	await frames(3)
	await _press(main.station.bench_buttons.drink)
	check(main.bench_menu.visible and not main.station.visible, "its station also opens from here")
	await _press(main.bench_menu.start_button)
	await tap(KEY_ESCAPE)
	check(main.station.visible and paused and c.cooked.get("drink", -1) == 0, "leaving halfway makes it plain, and goes back to the hearth")
	await _press(main.station.eat_button)
	check(c.served.get("main_dish", 0) == 3 and c.served.drink == 0 and c.cooked.is_empty(), "eating takes it along (%s)" % c.served)
	check(c.meal_names().any(func(line: String) -> bool: return "Perfect!" in line), "and the map screen says so")
	await toggle_station()
	check(not paused and main.get_node("Hud").visible, "back to normal")
