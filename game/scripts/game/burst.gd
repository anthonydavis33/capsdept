extends Node2D
## What is left of a defeated enemy: it's knocked away, then bursts into bits.

const Data := preload("res://scripts/core/data.gd")
const Effect := preload("res://scripts/game/effect.gd")
const BITS := 12
const BIT_SIZE := 5.0
const BIT_SECONDS := 0.45

var _sprite := Sprite2D.new()
var _splash := Effect.new()
var _bits := CPUParticles2D.new()
var _velocity: Vector2
var _time := 0.0


## Call before adding the burst to the tree. Copies how the enemy looked.
func setup(from: Sprite2D, direction: Vector2, color: Color) -> void:
	add_to_group("effects")
	for property: String in ["texture", "hframes", "vframes", "frame", "offset", "flip_h", "scale"]:
		_sprite.set(property, from.get(property))
	_velocity = direction * Data.pixels(Data.feel.kill_fly_distance) / Data.feel.kill_fly_seconds
	_bits.emitting = false
	_bits.one_shot = true
	_bits.explosiveness = 1.0
	_bits.amount = BITS
	_bits.lifetime = BIT_SECONDS
	_bits.direction = direction
	_bits.spread = 80.0 if direction != Vector2.ZERO else 180.0
	_bits.gravity = Vector2(0, 320)
	_bits.initial_velocity_min = 70.0
	_bits.initial_velocity_max = 210.0
	_bits.scale_amount_min = BIT_SIZE * 0.5
	_bits.scale_amount_max = BIT_SIZE
	_bits.color = color
	_bits.position = Vector2(0, -12)
	add_child(_sprite)
	add_child(_bits)
	_splash.setup("splash", Vector2(0, -12), color.lightened(0.15), 0.0, clampf(from.scale.x * from.texture.get_width() / from.hframes / 60.0, 0.6, 2.0))
	_splash.visible = false
	_splash.set_process(false)
	add_child(_splash)


func _process(delta: float) -> void:
	_time += delta
	if _sprite.visible:
		position += _velocity * delta
		_sprite.modulate = Color(3, 3, 3)
		if _time >= Data.feel.kill_fly_seconds:
			_sprite.visible = false
			_bits.emitting = true
			_splash.visible = true
			_splash.set_process(true)
	elif _time >= Data.feel.kill_fly_seconds + BIT_SECONDS + 0.1:
		queue_free()
