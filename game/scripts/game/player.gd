extends "res://scripts/game/fighter.gd"
## WASD moves, the mouse aims, and neither affects the other.

const RunState := preload("res://scripts/core/run_state.gd")
const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const GUN_HEIGHT := 0.9

var run: RunState
var aim_direction := Vector3.FORWARD
var _reload := 0.0
var _clicked := false  # so a quick click between physics ticks still fires


## Call before adding the player to the tree.
func setup(state: RunState) -> void:
	run = state


func _ready() -> void:
	_start(run.stat("max_health"))
	run.cooking.eaten.connect(_on_eaten)


func _on_eaten() -> void:
	vitals.set_max_health(run.stat("max_health"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_clicked = true


func _physics_process(delta: float) -> void:
	_update_vitals(delta)
	if vitals.is_dead():
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector3(input.x, 0.0, input.y) * Data.metres(run.stat("move_speed"))
	move_and_slide()
	_aim()
	_turn_towards(aim_direction, Data.balance.player.turn_speed, delta)
	_reload = maxf(_reload - delta, 0.0)
	if (_clicked or Input.is_action_pressed("attack")) and _reload <= 0.0:
		_clicked = false
		_reload = Data.balance.player.attack_interval
		_shoot()


func _aim() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var ground := Plane(Vector3.UP, global_position.y + GUN_HEIGHT)
	var point: Variant = ground.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if point == null:
		return
	var direction: Vector3 = point - global_position
	direction.y = 0.0
	if direction.length() > 0.1:
		aim_direction = direction.normalized()


func _shoot() -> void:
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(aim_direction, run.stat("attack_damage"), run.cooking.meal_effects())
	shot.position = position + Vector3.UP * GUN_HEIGHT
	get_parent().add_child(shot)


func debug_text() -> String:
	return _debug_lines(run.stat("move_speed"), run.stat("attack_damage"), run.cooking.meal_effects())
