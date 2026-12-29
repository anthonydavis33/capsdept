extends Node2D
## A stuffed date with a fuse. Whoever has it hands it on by touching someone else, and it goes off
## wherever it is then. From Stuffed Dates, and its guardian plays the same game with you.

const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const LIGHT := preload("res://art/effects/light.png")
const BOMBS := "date_bombs"
const OVER := Vector2(0, -46)
const FUSE := Color(1.0, 0.85, 0.4)
const BACK := Color(0.15, 0.06, 0.04, 0.85)
const HOT := Color(1.0, 0.35, 0.15, 0.8)

var carrier: Node2D
var passes := 0
var _seconds: float
var _left: float
var _touch: float
var _again: float
var _wait: float
var _others: Callable  # () -> everyone who could get it
var _go: Callable  # (spot, passes)
var _time := 0.0
var _sprite := Sprite2D.new()


func setup(who: Node2D, seconds: float, touch: float, again: float, others: Callable, go: Callable) -> void:
	carrier = who
	position = who.global_position
	_seconds = seconds
	_left = seconds
	_touch = touch
	_again = again
	_wait = again
	_others = others
	_go = go
	_sprite.texture = Data.icon("date")
	add_child(_sprite)
	z_index = 2


func _ready() -> void:
	add_to_group("shots")
	add_to_group(BOMBS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	_wait -= delta
	if is_instance_valid(carrier):
		position = carrier.global_position
	if _wait <= 0.0:
		for other: Node2D in _others.call():
			if other != carrier and other.global_position.distance_to(position) <= _touch:
				carrier = other
				position = other.global_position
				passes += 1
				_wait = _again
				Feel.sound("throw", 1.0 + 0.15 * passes)
				break
	if _left <= 0.0:
		queue_free()
		_go.call(position, passes)
		return
	var hurry := 1.0 - _left / _seconds
	_sprite.position = OVER + Vector2(0, -3.0 * absf(sin(_time * 7.0)))
	_sprite.scale = Vector2.ONE * (0.8 + 0.12 * passes + 0.12 * hurry * sin(_time * 30.0))
	_sprite.modulate = Color.WHITE.lerp(Color(2.0, 0.9, 0.7), 0.5 + 0.5 * sin(_time * (8.0 + 25.0 * hurry)))
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(LIGHT, Rect2(OVER - Vector2(34, 30), Vector2(68, 60)), false, HOT)
	draw_arc(OVER, 19.0, 0.0, TAU, 28, BACK, 6.0)
	draw_arc(OVER, 19.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(_left / _seconds, 0.0, 1.0), 28, FUSE, 3.0)
