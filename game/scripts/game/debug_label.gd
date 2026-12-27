extends CanvasLayer
## Text from the parent's debug_text(), pinned to it but drawn at screen size so it stays sharp.
## Only for developing: F1 turns all of them on or off. Players get overhead.gd and the HUD.

static var shown := false

@export var above := 44.0  # distance in screen pixels
@export var below := false  # under the parent instead of over it
@export var always := false  # ignores F1

@onready var label: Label = $Label


func _process(_delta: float) -> void:
	visible = shown or always
	if not visible:
		return
	var parent: Node2D = get_parent()
	label.text = parent.debug_text()
	label.reset_size()
	var spot := parent.get_global_transform_with_canvas().origin
	label.position = spot + Vector2(-label.size.x / 2.0, 20.0 if below else -above - label.size.y)
