extends "res://scripts/game/usable.gd"
## Where you put your primary weapon together. Only there once you found a part. Drawn in code, as a
## stand-in.

const SHADOW := preload("res://art/props/shadow.png")
const EDGE := Color(0.13, 0.07, 0.05)
const WOOD := Color(0.55, 0.34, 0.19)
const DARK := Color(0.36, 0.21, 0.13)
const STONE := Color(0.62, 0.62, 0.66)
const STONE_DARK := Color(0.47, 0.47, 0.52)
const SPARK := Color(1.0, 0.8, 0.35)
const WHEEL := Vector2(0, -20)
const RADIUS := 17.0

signal opened

var _time := 0.0


func setup(state: RunState) -> void:
	super(state)
	if not run.has_parts():
		queue_free()


func prompt() -> String:
	return "E: the grindstone"


func use() -> String:
	opened.emit()
	return ""


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(SHADOW, Rect2(-30, 7, 60, 12), false)
	draw_circle(WHEEL, RADIUS + 1.5, EDGE)
	draw_circle(WHEEL, RADIUS, STONE)
	draw_circle(WHEEL, RADIUS - 5.0, STONE_DARK)
	for i in 3:
		var way := Vector2.from_angle(_time * 1.6 + TAU * i / 3.0)
		draw_line(WHEEL + way * (RADIUS - 5.0), WHEEL + way * (RADIUS - 1.0), STONE_DARK, 2.0)
	for side: float in [-1.0, 1.0]:
		draw_line(WHEEL, Vector2(18.0 * side, 13), EDGE, 7.0)
		draw_line(WHEEL, Vector2(18.0 * side, 13), WOOD, 4.0)
	draw_rect(Rect2(-24, 1, 48, 7), EDGE)
	draw_rect(Rect2(-23, 2, 46, 4), DARK)
	draw_circle(WHEEL, 4.0, EDGE)
	draw_circle(WHEEL, 2.5, SPARK)
	for i in 3:
		var age := fmod(_time * 1.4 + i * 0.33, 1.0)
		draw_rect(Rect2(Vector2(15, -26) + Vector2(4.0 + 5.0 * i, -6.0 + 26.0 * age) * age, Vector2(2, 2)), Color(SPARK, 1.0 - age))
