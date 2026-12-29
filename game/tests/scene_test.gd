extends SceneTree
## Shared by the scene tests: real key and mouse events, and a save file of their own.
## With "-- --shots=folder" and no --headless they save screenshots instead. Aiming then follows the
## real mouse, so checks that need aim only count headless.

const Pantry := preload("res://tests/pantry.gd")
const Main := preload("res://scripts/game/main.gd")
const Enemy := preload("res://scripts/game/enemy.gd")
const Hit := preload("res://scripts/core/hit.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const TILE := 32.0

var failures := 0
var _watch := ErrorWatch.new()
var shots := ""
var mouse := Vector2.ZERO
var main: Main


func _initialize() -> void:
	OS.add_logger(_watch)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			shots = argument.trim_prefix("--shots=")
	_run()


## Overridden by each test.
func _run() -> void:
	pass


func start_game(save_path: String) -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = save_path
	Pantry.fill(main.run)
	main.with_opening = false
	root.add_child(main)
	await frames(3)


## An error in a script stops that function and nothing else, so a test could end well without testing
## anything. This counts them as failures.
class ErrorWatch extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			errors += 1


func finish(name: String) -> void:
	failures += _watch.errors
	if _watch.errors > 0:
		printerr("FAIL: %d errors in scripts" % _watch.errors)
	if shots != "":
		print("SHOTS SAVED")
	else:
		print("%s OK" % name if failures == 0 else "%s FAILED: %d" % [name, failures])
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


## Where to point to aim at a spot on the floor: chest height above it.
func screen(world: Vector2) -> Vector2:
	return root.get_canvas_transform() * (world + Vector2(0, -12))


## A spot in the room, in tiles from the middle.
func at(x: float, y: float) -> Vector2:
	return main.room.position + Vector2(x, y) * TILE


func shot(file: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(file + ".png"))


## Cooks straight through the rules, for tests that aren't about the station.
func eat(contents: Dictionary) -> void:
	for slot: String in contents:
		main.run.cooking.add(contents[slot])
		check(main.run.cooking.place(contents[slot], slot), "%s in %s" % [contents[slot], slot])
	main.run.cooking.eat()
	await frames(1)


## Opens it the way a player does, from next to the hearth, or closes it.
func toggle_station() -> void:
	if main.station.visible:
		await tap(KEY_ESCAPE)
		return
	var from := main.player.position
	main.player.position = main.room.position + main.room.get_node("CookingStation").position + Vector2(0, 45)
	await tap(KEY_E)
	main.player.position = from


## E on the way out, and then the Mycelium takes a moment.
func take_way_out() -> void:
	await tap(KEY_E)
	for i in 300:
		if not main._between_rooms:
			break
		await frames(1)
	await frames(3)


func aim_at(target: Node2D) -> void:
	await point_at(screen(target.global_position))


func clear_enemy() -> void:
	var on := main.room.enemies_on
	main.room.set_enemies(false)
	main.room.enemies_on = on
	main.room._respawn = 1000.0
	await frames(2)


## Like at(), spots are in the world, not in the room.
func add_enemy(kind: String, spot: Vector2) -> Enemy:
	return main.room.spawn_enemy(kind, main.room.to_local(spot), 1.0)


func new_enemy(spot: Vector2, kind: String = "tomato") -> Enemy:
	await clear_enemy()
	var enemy := add_enemy(kind, spot)
	await frames(1)
	return enemy


func lost(enemy: Enemy) -> float:
	return enemy.vitals.max_health - enemy.vitals.health


func still_enemy(spot: Vector2) -> Enemy:
	var enemy := add_enemy("tomato", spot)
	enemy.asleep = 1000.0
	return enemy


func click(which: MouseButton) -> void:
	await button(true, which)
	await button(false, which)
