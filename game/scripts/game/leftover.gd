extends Node2D
## What a hit can leave behind: an egg that hatches by itself, or a puffball that pops when an
## enemy steps on it.

const Fighter := preload("res://scripts/game/fighter.gd")
const SCALE := 0.75
const WOBBLE_SECONDS := 0.35

var prey: Node2D  # goes off when this steps on it, instead of an enemy
var _seconds: float  # until it hatches, or a puffball is gone
var _step_radius: float  # 0 for an egg
var _arms_after: float
var _go: Callable  # (where)
var _time := 0.0
var _sprite := Sprite2D.new()


func setup(spot: Vector2, picture: Texture2D, seconds: float, go: Callable, step_radius: float = 0.0, arms_after: float = 0.0) -> void:
	position = spot
	_seconds = seconds
	_step_radius = step_radius
	_arms_after = arms_after
	_go = go
	_sprite.texture = picture
	_sprite.scale = Vector2.ONE * SCALE
	add_child(_sprite)


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	if _step_radius <= 0.0:
		if _time >= _seconds - WOBBLE_SECONDS:
			_sprite.rotation = 0.35 * sin(_time * 45.0)
		if _time >= _seconds:
			_finish()
		return
	_sprite.scale = Vector2.ONE * SCALE * minf(0.3 + 0.7 * _time / _arms_after, 1.0)
	_sprite.modulate.a = clampf((_seconds - _time) / 0.5, 0.0, 1.0)
	if _time >= _seconds:
		queue_free()
	elif _time >= _arms_after:
		for enemy: Node2D in (get_tree().get_nodes_in_group("enemies") if prey == null else [prey]):
			if (enemy == prey or enemy.collision_layer & Fighter.ENEMY_LAYER) and global_position.distance_to(enemy.global_position) <= _step_radius:
				_finish()
				return


func _finish() -> void:
	queue_free()
	_go.call(global_position)
