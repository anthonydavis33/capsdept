extends Label3D
## Floating text from the parent's debug_text(). F1 turns all of them on or off.

static var shown := true

@export var always := false  # ignores F1


func _process(_delta: float) -> void:
	visible = shown or always
	if visible:
		text = get_parent().debug_text()
