extends Node2D
## Words chalked on the floor, around its position.

const Pad := preload("res://scripts/game/pad.gd")
const COLOR := Color(1.0, 0.97, 0.9, 0.7)
const LINE := 24.0

@export_multiline var text := ""
@export var font_size := 16

var _had_pad := false
var strong := false  # for things you have to read, on any ground


func _ready() -> void:
	z_index = -1 if strong else -2  # the ground of some rooms is at -2
	texture_filter = TEXTURE_FILTER_LINEAR


func _process(_delta: float) -> void:
	if _had_pad != Pad.used:
		_had_pad = Pad.used
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var lines := Pad.words(text).split("\n")
	for i in lines.size():
		draw_string_outline(font, Vector2(-400.0, (i - lines.size() / 2.0 + 0.7) * LINE), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 800.0, font_size, 6, Color(0.1, 0.06, 0.05, 0.85 if strong else 0.45))
		draw_string(font, Vector2(-400.0, (i - lines.size() / 2.0 + 0.7) * LINE), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 800.0, font_size, Color(COLOR, 1.0) if strong else COLOR)
