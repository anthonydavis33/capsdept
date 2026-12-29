extends Area2D
## A part for a primary weapon on the floor. Touch it, and it's yours at once.

const LIGHT := preload("res://art/effects/light.png")
const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SHADOW := preload("res://art/props/shadow.png")
const GLOW := Color(1.0, 0.85, 0.5)
const DARK := Color(0.1, 0.05, 0.12, 0.45)
const SIZE := 1.3

var part := ""
var _run: RunState


## Call before adding it to the tree.
func setup(run: RunState, what: String) -> void:
	_run = run
	part = what


func _ready() -> void:
	$Sprite.texture = Data.part_art(part)
	$Sprite.scale = Vector2.ONE * SIZE
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	$Sprite.position.y = -10.0 + roundf(2.0 * sin(Time.get_ticks_msec() / 250.0))
	queue_redraw()


func _draw() -> void:
	var glow := 46.0 + 4.0 * sin(Time.get_ticks_msec() / 300.0)
	draw_texture_rect(SHADOW, Rect2(-24, -4, 48, 14), false)
	var middle := Vector2(0, -10)
	draw_circle(middle, 24.0, DARK)  # so it stands out on sand as well
	for i in 2:
		draw_texture_rect(LIGHT, Rect2(middle - Vector2(glow, glow), Vector2(glow, glow) * 2.0), false, GLOW)
	draw_arc(middle, 24.0, 0.0, TAU, 32, GLOW, 2.0)


func _on_body_entered(_body: Node2D) -> void:
	if part != "" and not is_queued_for_deletion():
		_run.find_part(part)
		queue_free()


func debug_text() -> String:
	return part
