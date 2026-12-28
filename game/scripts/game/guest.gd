extends "res://scripts/game/usable.gd"
## Someone eating in the kitchen. You can't play as them, but they have a tip. After a run, one of them
## may want an ingredient, shown above their head, and has seen a torn page in the dungeon.

const Fighter := preload("res://scripts/game/fighter.gd")
const BREATH_SECONDS := 0.6
const LOOKS: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(1, 0)]
const LOOK_SECONDS := 1.7
const BUBBLE := Rect2(-19, -92, 38, 36)
const BUBBLE_LIFT := 52.0
const PAPER := Color(0.98, 0.95, 0.87)
const INK := Color(0.23, 0.13, 0.12)

signal heard  # a rumor

@export var picture: Texture2D
@export var title := ""
@export_multiline var tip := ""

var _wanted: Texture2D
var _time := randf() * 10.0


func _ready() -> void:
	$Sprite.texture = picture


func _wish() -> String:
	return "%d %s" % [int(Data.balance.pages.favor_count), Data.ingredients[run.favor.ingredient].name]


func _can_help() -> bool:
	return run.wants(title) and run.favor_count() >= int(Data.balance.pages.favor_count)


func prompt() -> String:
	return "E: give %s %s for a rumor" % [title, _wish()] if _can_help() else "E: talk to " + title


func use() -> String:
	if _can_help():
		run.do_favor()
		heard.emit()
		return "%s: Delicious! Now listen. There is a torn page behind the left door tonight.\nI don't know which room. But it moved." % title
	if run.wants(title):
		return "%s: Bring me %s, and I'll tell you where I saw a torn page. You have %d." % [title, _wish(), run.favor_count()]
	return "%s: %s" % [title, tip]


func _draw() -> void:
	if _wanted == null:
		return
	var tail := PackedVector2Array([Vector2(-6, -58), Vector2(6, -58), Vector2(0, -48)])
	draw_rect(BUBBLE.grow(2.0), INK)
	draw_colored_polygon([tail[0] + Vector2(-3, 0), tail[1] + Vector2(3, 0), tail[2] + Vector2(0, 4)], INK)
	draw_rect(BUBBLE, PAPER)
	draw_colored_polygon(tail, PAPER)
	draw_texture_rect(_wanted, Rect2(BUBBLE.get_center() - Vector2.ONE * 16.0, Vector2.ONE * 32.0), false)


func _process(delta: float) -> void:
	var wanted := Data.icon(run.favor.ingredient) if run != null and run.wants(title) else null
	if wanted != _wanted:
		_wanted = wanted
		lift = BUBBLE_LIFT if wanted != null else 0.0
		queue_redraw()
	_time += delta
	$Sprite.position.y = int(_time / BREATH_SECONDS) % 2
	$Sprite.frame = Fighter.direction_frame(LOOKS[int(_time / LOOK_SECONDS) % LOOKS.size()])
