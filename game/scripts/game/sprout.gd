extends "res://scripts/game/enemy.gd"
## Beetrice's sprout. Once it has grown, it heals her until it's cut down. The guardian of the Garden
## Tonic grows them as well.

const Effect := preload("res://scripts/game/effect.gd")
const ORB := preload("res://art/effects/orb.png")
const DROPS := 5

var mother: Node2D
var heals := 0.0  # percent per second, if it isn't the usual
var _age := 0.0


func is_grown() -> bool:
	return _age >= _stats.grow_seconds


func _act(to_target: Vector2, delta: float) -> void:
	facing = to_target.normalized()
	_age += delta
	if is_grown() and is_instance_valid(mother) and not mother.vitals.is_dead():
		mother.vitals.heal(mother.vitals.max_health * (heals if heals > 0.0 else _stats.heals_percent) / 100.0 * delta)


func _make_room() -> void:
	velocity = Vector2.ZERO


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.scale = Vector2.ONE * lerpf(0.5, 1.0, minf(_age / _stats.grow_seconds, 1.0))
	queue_redraw()


## Drops run along to her.
func _draw() -> void:
	if not is_grown() or not is_instance_valid(mother):
		return
	for i in DROPS:
		var spot := to_local(mother.global_position) * fmod(_age * 0.7 + float(i) / DROPS, 1.0)
		var part := Effect.loop_frame("orb", ORB, _age + i * 0.1)
		draw_texture_rect_region(ORB, Rect2((spot - part.size).round(), part.size * 2.0), part)
