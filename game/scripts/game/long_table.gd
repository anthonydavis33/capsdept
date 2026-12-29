extends "res://scripts/game/usable.gd"
## The Long Table, set once the Host has been beaten: one course after another without going home, each
## guarded by a page you wrote. The picture is a stand-in.

const LIGHT := preload("res://art/effects/light.png")
const SHADOW := preload("res://art/props/shadow.png")
const PLATE := preload("res://art/ui/main_dish.png")
const EDGE := Color(0.13, 0.07, 0.05)
const CLOTH := Color(0.88, 0.84, 0.76)
const FOLD := Color(0.68, 0.6, 0.6)
const RUNNER := Color(0.45, 0.16, 0.24)
const FLAME := Color(1.0, 0.8, 0.4)
const HALF := 74.0

signal opened

var _warned := false
var _time := 0.0


func setup(state: RunState) -> void:
	super(state)
	if run.host_wins == 0:
		queue_free()


func prompt() -> String:
	return "E: sit down at the Long Table"


## Without a meal it asks twice, like the big door.
func use() -> String:
	if run.cooking.meal.is_empty() and not _warned:
		_warned = true
		return "One course after another, and no way home but the safe rooms. You haven't eaten. Press {interact} again to sit down hungry."
	opened.emit()
	return ""


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(SHADOW, Rect2(-HALF - 8, 8, HALF * 2 + 16, 16), false)
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * (HALF - 10) - 4, 4, 8, 14), EDGE)
	draw_rect(Rect2(-HALF - 1, -17, HALF * 2 + 2, 32), EDGE)
	draw_rect(Rect2(-HALF, -16, HALF * 2, 18), CLOTH)
	draw_rect(Rect2(-HALF, 2, HALF * 2, 12), FOLD)
	draw_rect(Rect2(-HALF, -10, HALF * 2, 6), RUNNER)
	for i in 9:
		draw_rect(Rect2(-HALF + 8 + i * 17, 3, 2, 11), CLOTH.darkened(0.32))
	for x: float in [-52.0, 0.0, 52.0]:
		draw_texture_rect(PLATE, Rect2(x - 9, -17, 18, 18), false)
	for x: float in [-26.0, 26.0]:
		draw_rect(Rect2(x - 2, -26, 4, 16), CLOTH.lightened(0.4))
		var flicker := 2.0 * sin(_time * 9.0 + x)
		draw_texture_rect(LIGHT, Rect2(x - 30, -60, 60, 60), false, Color(FLAME, 0.55))
		draw_circle(Vector2(x, -30.0), 3.0 + flicker * 0.2, FLAME)
