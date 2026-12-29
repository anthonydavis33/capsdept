extends Node2D
## Shows on the floor where something is about to happen, and then calls whatever does it. It can
## also show what is thrown there. For attacks that go on while whoever started them does something else.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const COLOR := Color(1.0, 0.5, 0.12, 0.35)
const ARC := 52.0

var marker := SwingMarker.new()
var follows: Node2D  # goes where this goes
var _seconds: float
var _go: Callable  # ()
var _time := 0.0
var _thrown: Sprite2D
var _from := Vector2.ZERO


## Radius is in pixels. Change the marker for lanes or the directions of shots.
func setup(spot: Vector2, seconds: float, radius: float, go: Callable) -> void:
	position = spot
	_seconds = seconds
	_go = go
	marker.radius = radius
	marker.color = COLOR
	marker.share = 0.0
	marker.z_index = -1
	add_child(marker)


func throw(picture: Texture2D, from: Vector2, size: float = 0.8) -> void:
	_from = from - position
	_thrown = Sprite2D.new()
	_thrown.texture = picture
	_thrown.scale = Vector2.ONE * size
	_thrown.position = _from
	_thrown.z_index = 1
	add_child(_thrown)


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	var share := minf(_time / _seconds, 1.0)
	marker.share = share
	if is_instance_valid(follows):
		position = follows.global_position
	if _thrown != null:
		_thrown.position = _from.lerp(Vector2.ZERO, share) + Vector2.UP * sin(share * PI) * ARC
		_thrown.rotation += 9.0 * delta
	if share >= 1.0:
		queue_free()
		_go.call()
