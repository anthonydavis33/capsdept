extends "res://scripts/game/enemy.gd"
## A dish the Critic sent back. It does nothing for you until you smash this.

const Cooking := preload("res://scripts/core/cooking.gd")
const CHINA := Color(0.95, 0.94, 0.9)
const RIM := Color(0.72, 0.2, 0.25)
const DARK := Color(0.15, 0.1, 0.12)
const DROP_SECONDS := 0.3
const DROP_HEIGHT := 60.0

var dish := ""
var _cooking: Cooking
var _age := 0.0


func hold(id: String, cooking: Cooking) -> void:
	dish = id
	_cooking = cooking
	sprite.texture = load("res://art/ui/%s.png" % id)
	cooking.send_back(id)


## However it goes, the dish works again.
func _exit_tree() -> void:
	if _cooking != null:
		_cooking.serve_again(dish)


## Never moved, or it could end up out of reach.
func _make_room() -> void:
	velocity = Vector2.ZERO


func _update_vitals(delta: float) -> void:
	super(delta)
	_age += delta
	sprite.flip_h = false
	sprite.position.y = -DROP_HEIGHT * (1.0 - minf(_age / DROP_SECONDS, 1.0))
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(0, 2.0 + sprite.position.y)
	draw_set_transform(middle, 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, 27.0, DARK)
	draw_circle(Vector2.ZERO, 25.0, CHINA)
	draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 32, RIM, 2.5)


func debug_text() -> String:
	return super() + "\n" + Data.dish_name(dish) if dish != "" else ""
