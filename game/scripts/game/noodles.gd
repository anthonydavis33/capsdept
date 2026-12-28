extends Node2D
## Carbonara: a few strands that reel an enemy in. Only shows it: flavors.gd does the pulling.

const PASTA := Color(1.0, 0.87, 0.5)
const EDGE := Color(0.42, 0.24, 0.1)
const STRANDS: Array[float] = [-5.0, 0.0, 5.0]
const POINTS := 14
const SECONDS := 0.4

var _enemy: Node2D
var _end := Vector2.ZERO
var _time := 0.0


func setup(spot: Vector2, enemy: Node2D) -> void:
	position = spot
	_enemy = enemy
	_end = enemy.global_position - spot


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= SECONDS:
		queue_free()
	elif is_instance_valid(_enemy):
		_end = to_local(_enemy.global_position) + Vector2(0, -10)


func _draw() -> void:
	var side := _end.normalized().orthogonal()
	var seen := 1.0 - _time / SECONDS
	var lines: Array[PackedVector2Array] = []
	for apart in STRANDS:
		var line := PackedVector2Array()
		for i in POINTS:
			var share := i / (POINTS - 1.0)
			var wave := sin(share * 11.0 + _time * 16.0 + apart) * 4.0 * sin(share * PI)
			line.append(_end * share + side * (apart * sin(share * PI) + wave))
		lines.append(line)
	for line in lines:
		draw_polyline(line, Color(EDGE, seen), 5.0)
	for line in lines:
		draw_polyline(line, Color(PASTA, seen), 2.5)
