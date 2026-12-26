extends Node2D
## Hatches from a Deviled Egg. Flies at the nearest enemy and burns it, for a while.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const IMPS := "imps"
const COLOR := Color(1.7, 0.55, 0.4)
const HORNS := Color(0.6, 0.05, 0.05)
const FADE_SECONDS := 0.4

var _left: float
var _speed: float
var _reach: float
var _wait: float
var _bite: Callable  # (enemy)
var _bite_in := 0.0
var _time := 0.0
var _sprite := Sprite2D.new()


func setup(spot: Vector2, rules: Dictionary, bite: Callable) -> void:
	position = spot
	_left = rules.seconds
	_speed = Data.pixels(rules.speed)
	_reach = Data.pixels(rules.bite_radius)
	_wait = rules.bite_wait
	_bite = bite
	_sprite.texture = Data.icon("egg")
	_sprite.scale = Vector2.ONE * 0.8
	_sprite.show_behind_parent = true
	add_child(_sprite)
	z_index = 1


func _ready() -> void:
	add_to_group("shots")
	add_to_group(IMPS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	_bite_in -= delta
	if _left <= 0.0:
		queue_free()
		return
	modulate = Color(COLOR, minf(_left / FADE_SECONDS, 1.0))
	_sprite.position.y = -12.0 - 4.0 * absf(sin(_time * 9.0))
	queue_redraw()
	var nearest: Node2D = null
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.collision_layer & Fighter.ENEMY_LAYER and not enemy.vitals.is_dead():
			if nearest == null or position.distance_to(enemy.global_position) < position.distance_to(nearest.global_position):
				nearest = enemy
	if nearest == null:
		return
	if position.distance_to(nearest.global_position) > _reach * 0.8:
		position = position.move_toward(nearest.global_position, _speed * delta)
	elif _bite_in <= 0.0:
		_bite_in = _wait
		_bite.call(nearest)


func _draw() -> void:
	for side: float in [-1.0, 1.0]:
		var root := _sprite.position + Vector2(5.0 * side, -9)
		draw_line(root, root + Vector2(4.0 * side, -7), HORNS, 3.0)
