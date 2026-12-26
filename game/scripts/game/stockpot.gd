extends "res://scripts/game/usable.gd"
## The pot in a safe room. Press E to put in ingredients from the bag, or to eat what's in it.

const Stew := preload("res://scripts/core/stew.gd")
const BUBBLE := Color(1.0, 0.85, 0.5, 0.9)
const BUBBLES := 4

signal opened(stew: Stew)

var stew: Stew  # from the room's info
var _time := 0.0


func prompt() -> String:
	if stew == null or stew.parts.is_empty():
		return "E: stockpot"
	return "E: stockpot (%d inside)" % stew.parts.size()


func use() -> String:
	opened.emit(stew)
	return ""


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if stew == null or stew.parts.is_empty():
		return
	for i in BUBBLES:
		var share := fmod(_time * 0.8 + float(i) / BUBBLES, 1.0)
		draw_circle(Vector2(-12 + i * 8, -20 - 16 * share), 3.0 * (1.0 - share) + 1.0, Color(BUBBLE, 1.0 - share))
