extends "res://scripts/game/usable.gd"
## Where Primes and a Spore become one with a trait. Only there once Spores of level 6 can be found.
## The picture is a stand-in.

const LIGHT := preload("res://art/effects/light.png")
const SPORE_ART := preload("res://art/ui/spore.png")
const SHADOW := preload("res://art/props/shadow.png")
const EDGE := Color(0.13, 0.07, 0.05)
const WOOD := Color(0.55, 0.34, 0.19)
const DARK := Color(0.36, 0.21, 0.13)
const GLOW := Color(0.35, 0.75, 1.0)

signal opened

var _time := 0.0


func setup(state: RunState) -> void:
	super(state)
	if not run.can_cure():
		queue_free()


func prompt() -> String:
	return "E: the Curing Table"


func use() -> String:
	opened.emit()
	return ""


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var glow := 38.0 + 3.0 * sin(_time * 2.0)
	draw_texture_rect(LIGHT, Rect2(-glow, 4.0 - glow, glow * 2.0, glow * 2.0), false, Color(GLOW, 0.6))
	draw_texture_rect(SHADOW, Rect2(-32, 7, 64, 12), false)
	for x: float in [-25.0, 18.0]:
		draw_rect(Rect2(x - 1, 2, 9, 13), EDGE)
		draw_rect(Rect2(x, 2, 7, 12), DARK)
	draw_rect(Rect2(-29, -13, 58, 21), EDGE)
	draw_rect(Rect2(-28, -12, 56, 14), WOOD)
	draw_rect(Rect2(-28, -7, 56, 1), DARK)
	draw_rect(Rect2(-28, 3, 56, 4), DARK)


## Kept apart from the glow, which lies behind the picture.
func _ready() -> void:
	var spore := Sprite2D.new()
	spore.texture = SPORE_ART
	spore.position = Vector2(0, -52)
	spore.scale = Vector2.ONE * 0.7
	add_child(spore)
	var float_up := spore.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	float_up.tween_property(spore, "position:y", -56.0, 1.1)
	float_up.tween_property(spore, "position:y", -52.0, 1.1)
