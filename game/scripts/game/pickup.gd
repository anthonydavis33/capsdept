extends Area3D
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
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(str(Data.ingredient_of(item).color))
	$Mesh.material_override = material


func _process(delta: float) -> void:
	$Mesh.rotate_y(delta * 2.0)


func _on_body_entered(_body: Node3D) -> void:
	if count > 0:
		_cooking.add(item, count)
		count = 0
		queue_free()


func debug_text() -> String:
	return "%s x%d" % [Data.item_name(item), count]
