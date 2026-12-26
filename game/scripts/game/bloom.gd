extends Node2D
## A flower that grew where an attack landed. It shoots now and then until it wilts.

const PETALS := Color(1.0, 0.45, 0.7)
const LEAVES := Color(0.35, 0.65, 0.25)
const FLOWER := preload("res://art/effects/flower.png")
const GROW_SECONDS := 0.3

var _left: float
var _interval: float
var _wait: float
var _shoot: Callable  # (from)
var _time := 0.0


func setup(spot: Vector2, seconds: float, interval: float, shoot: Callable) -> void:
	position = spot
	_left = seconds
	_interval = interval
	_wait = interval * 0.5
	_shoot = shoot


func _ready() -> void:
	add_to_group("shots")  # cleared along with them


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	_wait -= delta
	if _left <= 0.0:
		queue_free()
		return
	if _wait <= 0.0:
		_wait += _interval
		_shoot.call(global_position)
	queue_redraw()


func _draw() -> void:
	var size := minf(minf(_time, _left) / GROW_SECONDS, 1.0)
	var head := Vector2(2.0 * sin(_time * 4.0), -16.0) * size
	draw_line(Vector2.ZERO, head, LEAVES, 3.0)
	draw_set_transform(head, sin(_time * 2.0) * 0.3, Vector2.ONE * size)
	draw_texture(FLOWER, -FLOWER.get_size() / 2.0)
