extends Node2D
## A patch of burning floor, or anything else on it that hurts you. Small and harmless at first, so you see it coming.

const Hit := preload("res://scripts/core/hit.gd")
const Effect := preload("res://scripts/game/effect.gd")
const LIGHT := preload("res://art/effects/light.png")
const FIRE := preload("res://art/effects/fire.png")
const PUDDLE := preload("res://art/effects/puddle.png")
const FIRE_WIDTH := 36.0  # what of the picture burns, in pixels
const PUDDLE_WIDTH := 58.0
const OUTSIDE := Color(1.0, 0.35, 0.08, 0.75)
const INSIDE := Color(1.0, 0.8, 0.3, 0.85)
const FADE_SECONDS := 0.4

var outside := OUTSIDE
var inside := INSIDE
var kind := ""  # of damage, for what isn't fire
var _target: Node2D
var _damage: float
var _radius: float
var _grows: float
var _left: float
var _time := 0.0


## Call before adding the flame to the tree.
func setup(target: Node2D, damage: float, radius: float, grows: float, seconds: float) -> void:
	_target = target
	_damage = damage
	_radius = radius
	_grows = grows
	_left = seconds
	z_index = -1


func _ready() -> void:
	add_to_group("shots")


func go_out() -> void:
	_left = minf(_left, FADE_SECONDS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if _time >= _grows and _left > FADE_SECONDS and is_instance_valid(_target):
		if global_position.distance_to(_target.global_position) <= _radius:
			_target.take_hit(Hit.new(_damage).of("fire" if outside == OUTSIDE else kind, true))


func _draw() -> void:
	var size := _radius * minf(minf(0.35 + 0.65 * _time / _grows, 1.0), _left / FADE_SECONDS)
	size *= 1.0 + 0.08 * sin(_time * 17.0 + position.x)
	var time := _time + absf(position.x + position.y) * 0.037  # so they don't all flicker alike
	if outside != OUTSIDE:
		_draw_loop("puddle", PUDDLE, time, size * 2.0 / PUDDLE_WIDTH, 0.5, outside if _time < _grows else inside)
		return
	draw_texture_rect(LIGHT, Rect2(-Vector2.ONE * size * 1.35, Vector2.ONE * size * 2.7), false, Color(outside, 0.55))
	_draw_loop("fire", FIRE, time, size * 2.0 / FIRE_WIDTH, 0.58, Color.WHITE if _time >= _grows else Color(1, 1, 1, 0.65))


## `foot` is how far down the picture its middle on the floor is.
func _draw_loop(id: String, picture: Texture2D, time: float, size: float, foot: float, paint: Color) -> void:
	var part := Effect.loop_frame(id, picture, time)
	draw_texture_rect_region(picture, Rect2(-part.size * size * Vector2(0.5, foot), part.size * size), part, paint)
