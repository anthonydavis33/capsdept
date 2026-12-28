extends "res://scripts/game/usable.gd"
## The hearth. Walk up to it and press E to open the cooking screen.

signal opened

const LIGHT := preload("res://art/effects/light.png")
const COLD := Color(0.35, 0.35, 0.45)
const GLOW := Color(1.0, 0.75, 0.35)

var _time := 0.0


func prompt() -> String:
	return "E: cook" if run.is_open("hearth") else "E: look at the hearth"


func use() -> String:
	if not run.is_open("hearth"):
		return "It's cold, and there's nothing to cook. There must be something behind the left door."
	opened.emit()
	return ""


func _process(delta: float) -> void:
	_time += delta
	$Sprite.modulate = Color.WHITE if run.is_open("hearth") else COLD
	queue_redraw()


## Glows until you've cooked for the first time.
func _draw() -> void:
	if run != null and run.is_open("hearth") and run.cooking.known.is_empty():
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		var glow := 70.0 + 8.0 * pulse
		draw_texture_rect(LIGHT, Rect2(-glow, 30.0 - glow, glow * 2.0, glow * 2.0), false, Color(GLOW, 0.55 + 0.45 * pulse))
