extends Area2D
## A torn page of the First Cookbook on the floor, about one recipe. Touch it to read it.

const LIGHT := preload("res://art/effects/light.png")
const RunState := preload("res://scripts/core/run_state.gd")
const Feel := preload("res://scripts/game/feel.gd")
const GLOW := Color(1.0, 0.85, 0.5)

var recipe: String
var _run: RunState


## Call before adding it to the tree.
func setup(run: RunState, id: String) -> void:
	_run = run
	recipe = id


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	$Sprite.position.y = roundf(2.0 * sin(Time.get_ticks_msec() / 250.0)) - 4.0
	queue_redraw()


func _draw() -> void:
	var glow := 34.0 + 4.0 * sin(Time.get_ticks_msec() / 300.0)
	draw_texture_rect(LIGHT, Rect2(-glow, -glow, glow * 2.0, glow * 2.0), false, GLOW)


func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	Feel.found(body, "Torn page", GLOW)
	_run.read_page(recipe)


func debug_text() -> String:
	return "torn page: " + recipe
