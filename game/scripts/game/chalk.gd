extends Node2D
## Words chalked on the floor, around its position.

const COLOR := Color(1.0, 0.97, 0.9, 0.5)
const LINE := 24.0

@export_multiline var text := ""
@export var font_size := 16


func _ready() -> void:
	z_index = -2
	texture_filter = TEXTURE_FILTER_LINEAR


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var lines := text.split("\n")
	for i in lines.size():
		draw_string(font, Vector2(-400.0, (i - lines.size() / 2.0 + 0.7) * LINE), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 800.0, font_size, COLOR)
