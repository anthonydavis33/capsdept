extends Node2D
## Grows out of a Garden Tonic, and heals whoever stands by it: you, but enemies as well.

const Data := preload("res://scripts/core/data.gd")
const Effect := preload("res://scripts/game/effect.gd")
const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const LIGHT := preload("res://art/effects/light.png")
const PLANT := preload("res://art/props/garden_pots.png")
const ORB := preload("res://art/effects/orb.png")
const GREEN := Color(0.55, 1.0, 0.45, 0.4)
const GROW_SECONDS := 0.3
const FADE_SECONDS := 0.4

var _player: Node2D
var _rules: Dictionary
var _left: float
var _wait := 0.0
var _time := 0.0
var _sprite := Sprite2D.new()
var _area := SwingMarker.new()


func setup(spot: Vector2, player: Node2D, rules: Dictionary) -> void:
	position = spot + Vector2(24, -4)
	_player = player
	_rules = rules
	_left = rules.seconds
	_wait = rules.again
	_sprite.texture = PLANT
	_sprite.offset.y = -PLANT.get_height() / 2.0 + 6.0
	_area.style = SwingMarker.POWDER
	_area.color = GREEN
	_area.radius = Data.pixels(rules.radius)
	_area.z_index = -1
	add_child(_area)
	add_child(_sprite)


func _ready() -> void:
	add_to_group("shots")


func _near(who: Node2D) -> bool:
	return who.global_position.distance_to(global_position) <= Data.pixels(_rules.radius)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	_wait -= delta
	if _left <= 0.0:
		queue_free()
		return
	_sprite.scale = Vector2.ONE * minf(_time / GROW_SECONDS, 1.0)
	modulate.a = minf(_left / FADE_SECONDS, 1.0)
	queue_redraw()
	if _wait > 0.0:
		return
	_wait += _rules.again
	if _near(_player):
		_player.vitals.heal(_rules.heals)
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if _near(enemy):
			enemy.vitals.heal(_rules.enemies)


## Drops run to whoever it heals.
func _draw() -> void:
	draw_texture_rect(LIGHT, Rect2(-50, -55, 100, 90), false, GREEN)
	for who: Node2D in [_player] + get_tree().get_nodes_in_group("enemies"):
		if not _near(who) or who.vitals.health >= who.vitals.max_health:
			continue
		for i in 3:
			var spot := to_local(who.global_position) * fmod(_time * 1.2 + i / 3.0, 1.0)
			var part := Effect.loop_frame("orb", ORB, _time + i * 0.1)
			draw_texture_rect_region(ORB, Rect2((spot - part.size / 2.0).round() + Vector2(0, -10), part.size), part)
