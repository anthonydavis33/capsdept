extends Area2D
## An ingredient on the floor. Touch it to collect it.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")

var item: String
var count: int
var _run: RunState


## Call before adding the pickup to the tree.
func setup(run: RunState, what: String, amount: int) -> void:
	_run = run
	item = what
	count = amount


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	$Sprite.texture = Data.icon(item)


func _process(_delta: float) -> void:
	$Sprite.position.y = roundf(2.0 * sin(Time.get_ticks_msec() / 250.0))


func _on_body_entered(_body: Node2D) -> void:
	if count > 0:
		_run.collect(item, count)
		count = 0
		queue_free()


func debug_text() -> String:
	return "%s x%d" % [Data.item_name(item), count]
