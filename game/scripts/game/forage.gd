extends "res://scripts/game/usable.gd"
## A mushroom that grows after a fight, from a Forager's Plate. Picking it turns one flavor of your
## Main Dish into another. There are always two, and the other one goes.

const Feel := preload("res://scripts/game/feel.gd")
const LIGHT := preload("res://art/effects/light.png")
const MUSHROOM := preload("res://art/props/garden_mushrooms.png")
const GROW_SECONDS := 0.4
const DARK := Color(0.08, 0.12, 0.1, 0.85)

var from: String
var to: String
var rivals: Array = []
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func prompt() -> String:
	return "E: turn %s into %s" % [_name(from), _name(to)] if is_there() else ""


func is_there() -> bool:
	return not is_queued_for_deletion()


func use() -> String:
	run.cooking.turn_flavor(from, to)
	Feel.found(self, "%s!" % _name(to), _color())
	for one: Node2D in rivals:
		one.queue_free()
	return "Your Main Dish has the flavor of %s now, instead of %s." % [_name(to), _name(from)]


static func _name(flavor: String) -> String:
	return Data.ingredients[Data.twist(flavor).ingredient].name


func _color() -> Color:
	return Color(str(Data.ingredients[Data.twist(to).ingredient].color))


func _draw() -> void:
	var size := minf(_time / GROW_SECONDS, 1.0)
	draw_texture_rect(LIGHT, Rect2(-46, -44, 92, 72), false, Color(_color(), 0.7))
	var tall := MUSHROOM.get_height() * size
	draw_texture_rect(MUSHROOM, Rect2(-MUSHROOM.get_width() / 2.0, 12.0 - tall, MUSHROOM.get_width(), tall), false)
	var spot := Vector2(0, -40.0 + roundf(2.0 * sin(_time * 3.0)))
	draw_circle(spot, 17.0 * size, DARK)
	draw_arc(spot, 17.0 * size, 0.0, TAU, 28, _color(), 2.0)
	var icon := Data.icon(Data.twist(to).ingredient)
	draw_texture_rect(icon, Rect2(spot - Vector2(12, 12) * size, Vector2(24, 24) * size), false)
