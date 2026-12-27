extends Area2D
## A Spore on the floor. Touch it to collect it.

const Spore := preload("res://scripts/core/spore.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const GLOW := Color(0.35, 0.75, 1.0, 0.25)

signal taken(text: String)

var spore: Dictionary
var _run: RunState


## Call before adding it to the tree.
func setup(run: RunState, what: Dictionary) -> void:
	_run = run
	spore = what


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	$Sprite.position.y = roundf(2.0 * sin(Time.get_ticks_msec() / 250.0))
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 17.0 + 2.0 * sin(Time.get_ticks_msec() / 300.0), GLOW)


func _on_body_entered(_body: Node2D) -> void:
	if not spore.is_empty() and not is_queued_for_deletion():
		_run.collect_spore(spore)
		taken.emit("%s: %s." % [Spore.title(spore), Spore.mod_names(spore)])
		queue_free()


func debug_text() -> String:
	return Spore.title(spore)
