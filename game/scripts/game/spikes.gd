extends StaticBody2D
## A row of frozen spikes, from Prickly Pear Sorbet. Enemies can't get through and hurt themselves on
## it, you and all shots can. A row that a guardian left stops nobody, but hurts you.

const Fighter := preload("res://scripts/game/fighter.gd")
const ROWS := "spike_rows"
const APART := 13.0
const ICE := Color(0.62, 0.9, 1.0)
const PINK := Color(1.0, 0.5, 0.62)
const DARK := Color(0.16, 0.12, 0.3)
const GROW_SECONDS := 0.12
const MELT_SECONDS := 0.3

var prey: Node2D
var _end: Vector2
var _left: float
var _touch: float
var _again: float
var _go: Callable  # (who)
var _time := 0.0
var _touched: Dictionary[int, float] = {}


func setup(from: Vector2, to: Vector2, seconds: float, touch: float, again: float, go: Callable) -> void:
	position = from
	_end = to - from
	_left = seconds + MELT_SECONDS
	_touch = touch
	_again = again
	_go = go
	collision_layer = 0
	collision_mask = 0


func _ready() -> void:
	add_to_group("shots")
	if prey != null:
		return
	collision_layer = Fighter.ENEMY_WALL_LAYER
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(_end.length(), 8.0)
	shape.position = _end / 2.0
	shape.rotation = _end.angle()
	add_child(shape)


func melt() -> void:
	_left = minf(_left, MELT_SECONDS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	queue_redraw()
	if _left <= 0.0:
		queue_free()
		return
	if _left <= MELT_SECONDS:
		collision_layer = 0
		return
	if _time < GROW_SECONDS:
		return
	for who: Node2D in (get_tree().get_nodes_in_group("enemies") if prey == null else [prey]):
		if who != prey and (not who.collision_layer & Fighter.ENEMY_LAYER or who.vitals.is_dead()):
			continue
		var there := who.global_position - global_position
		if there.distance_to(Geometry2D.get_closest_point_to_segment(there, Vector2.ZERO, _end)) > _touch:
			continue
		if _time - _touched.get(who.get_instance_id(), -INF) >= _again:
			_touched[who.get_instance_id()] = _time
			_go.call(who)


func _draw() -> void:
	var size := minf(_time / GROW_SECONDS, 1.0) * clampf(_left / MELT_SECONDS, 0.0, 1.0)
	var paint := ICE if prey == null else PINK
	var count := maxi(int(_end.length() / APART), 1)
	for i in count + 1:
		var foot := (_end * i / count).round() + Vector2(0, 5)
		var tall := (17.0 + 7.0 * sin(i * 2.4)) * size
		var lean := 4.0 * sin(i * 1.7)
		draw_colored_polygon([foot + Vector2(-7, 2), foot + Vector2(lean, -tall - 3.0), foot + Vector2(7, 2)], DARK)
		draw_colored_polygon([foot + Vector2(-5, 1), foot + Vector2(lean, -tall), foot + Vector2(5, 1)], paint)
		draw_colored_polygon([foot + Vector2(-5, 1), foot + Vector2(lean, -tall), foot + Vector2(-1, 1)], paint.lightened(0.5))
