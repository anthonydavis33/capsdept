extends Area2D
## An ingredient on the floor. Touch it to add it to stock.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

var item: String
var count: int
var _cooking: Cooking


## Call before adding the pickup to the tree.
func setup(cooking: Cooking, what: String, amount: int) -> void:
	_cooking = cooking
	item = what
	count = amount


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	$Sprite.texture = Data.icon(item)


func _process(_delta: float) -> void:
	$Sprite.position.y = roundf(sin(Time.get_ticks_msec() / 250.0))


func _on_body_entered(_body: Node2D) -> void:
	if count > 0:
		_cooking.add(item, count)
		count = 0
		queue_free()


func debug_text() -> String:
	return "%s x%d" % [Data.item_name(item), count]
