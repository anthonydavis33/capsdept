extends "res://scripts/game/steam.gd"
## The player's steam: sweeps once across where you aimed, then it's over.

const SWEEP := 0.45  # radians to each side
const BODY := 8.0

var _aim: Vector2
var _longest: float
var _seconds: float
var _again: float
var _touch: Callable  # (enemy, way)
var _over: Callable  # (end, touched enemies)
var _age := 0.0
var _touched: Dictionary[int, float] = {}  # enemy's instance id -> when


func setup(spot: Vector2, aim: Vector2, longest: float, seconds: float, again: float, touch: Callable, over: Callable) -> void:
	position = spot
	_aim = aim
	_longest = longest
	_seconds = seconds
	_again = again
	_touch = touch
	_over = over
	thickness = 11.0
	color = Color(0.85, 0.95, 1.0, 0.5)
	edge = Color(0.3, 0.65, 1.0, 0.4)  # blue, so it isn't mistaken for a Kettle's


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_age += delta
	point(_aim.rotated(lerpf(-SWEEP, SWEEP, minf(_age / _seconds, 1.0))), _longest)
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		var id := enemy.get_instance_id()
		if enemy.collision_layer & Fighter.ENEMY_LAYER and not enemy.vitals.is_dead() and _age - _touched.get(id, -INF) >= _again and touches(enemy.global_position, BODY):
			_touched[id] = _age
			_touch.call(enemy, way)
	if _age >= _seconds:
		queue_free()
		var found: Array[Node2D] = []
		for id in _touched:
			var enemy := instance_from_id(id)
			if enemy != null and not enemy.is_queued_for_deletion():
				found.append(enemy)
		_over.call(global_position + _aim * minf(reach, _longest * 0.7) if found.is_empty() else found[0].global_position, found)
