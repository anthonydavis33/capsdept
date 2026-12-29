extends Node2D
## What is left of something that died in the smoke, from Smokehouse. It glows until something sets it
## off. A dash through it does, whoever left it.

const Fighter := preload("res://scripts/game/fighter.gd")
const PICTURE := preload("res://art/effects/puffball.png")
const LIGHT := preload("res://art/effects/light.png")
const HEAPS := "heaps"
const ASH := Color(0.42, 0.36, 0.36)
const GLOW := Color(1.0, 0.45, 0.12)
const SMOKE := Color(0.75, 0.72, 0.75, 0.45)
const GROW_SECONDS := 0.3

var _player: Fighter
var _touch: float
var _lit: Callable  # ()
var _time := 0.0
var _sprite := Sprite2D.new()


func setup(spot: Vector2, player: Fighter, touch: float, lit: Callable) -> void:
	position = spot
	_player = player
	_touch = touch
	_lit = lit
	_sprite.texture = PICTURE
	_sprite.modulate = ASH
	add_child(_sprite)
	z_index = -1


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	_sprite.scale = Vector2.ONE * minf(_time / GROW_SECONDS, 1.0) * 1.3
	_sprite.modulate = ASH.lerp(GLOW, 0.35 + 0.3 * sin(_time * 5.0))
	queue_redraw()
	if _time >= GROW_SECONDS and _player._dash_left > 0.0 and _player.global_position.distance_to(global_position) <= _touch:
		_lit.call()


func _draw() -> void:
	draw_texture_rect(LIGHT, Rect2(-48, -36, 96, 72), false, Color(GLOW, 0.5 + 0.2 * sin(_time * 5.0)))
	for i in 3:
		var share := fmod(_time * 0.5 + i / 3.0, 1.0)
		draw_circle(Vector2(5.0 * sin(_time * 2.0 + i * 2.0), -8.0 - 34.0 * share), 3.0 + 4.0 * share, Color(SMOKE, SMOKE.a * (1.0 - share)))
