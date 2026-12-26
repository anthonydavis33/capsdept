extends Node2D
## Something on the floor that does something to enemies who touch it: poison, acid, fire, butter,
## honey or a stink cloud. Never hurts the player.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const FADE_SECONDS := 0.35
const GROW_SECONDS := 0.12
const PATCHES := "patches"

var touch: Callable  # (enemy)
var again := INF  # seconds before it does it to the same enemy again
var color := Color.WHITE
var radius := 20.0
var _left: float
var _time := 0.0
var _touched: Dictionary[int, float] = {}  # enemy's instance id -> when


func setup(spot: Vector2, seconds: float, size: float, paint: Color, what: Callable = Callable()) -> void:
	position = spot
	_left = seconds + FADE_SECONDS
	radius = size
	color = paint
	touch = what
	z_index = -1


func _ready() -> void:
	add_to_group("shots")  # cleared along with them
	add_to_group(PATCHES)


func fade() -> void:
	_left = minf(_left, FADE_SECONDS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if not touch.is_valid() or _left <= FADE_SECONDS:
		return
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(enemy.global_position) > radius or not enemy.collision_layer & Fighter.ENEMY_LAYER:
			continue
		var id := enemy.get_instance_id()
		if not enemy.vitals.is_dead() and _time - _touched.get(id, -INF) >= again:
			_touched[id] = _time
			touch.call(enemy)
			if is_queued_for_deletion():
				return


func _draw() -> void:
	var size := radius * minf(0.4 + 0.6 * _time / GROW_SECONDS, 1.0)
	var paint := color
	paint.a *= clampf(_left / FADE_SECONDS, 0.0, 1.0)
	draw_circle(Vector2.ZERO, size, paint)
	draw_circle(Vector2(-size * 0.2, -size * 0.2), size * (0.5 + 0.06 * sin(_time * 7.0 + position.x)), Color(paint.lightened(0.35), paint.a * 0.8))
