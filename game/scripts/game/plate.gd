extends "res://scripts/game/enemy.gd"
## A dish the Critic sent back. It does nothing for you until you smash this.

const Cooking := preload("res://scripts/core/cooking.gd")
const CHINA := preload("res://art/characters/plate.png")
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
	draw_texture(CHINA, Vector2(0, 2.0 + sprite.position.y) - CHINA.get_size() / 2.0)


func debug_text() -> String:
	return super() + "\n" + Data.dish_name(dish) if dish != "" else ""
