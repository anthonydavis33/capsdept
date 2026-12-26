extends Control
## Who you're playing, and small pictures in front of the lines of the info text.

const Data := preload("res://scripts/core/data.gd")
const ICONS := {
	"Health": preload("res://art/ui/heart.png"), "Blocks": preload("res://art/ui/shield.png"),
	"Potions": preload("res://art/ui/potion.png"), "Bag:": preload("res://art/ui/bag.png"),
	"Knocked out": preload("res://art/ui/skull.png"),
}
const PORTRAIT_AT := Vector2(222, 12)
const BACK := Color(0.16, 0.13, 0.15)

var chef := "button":
	set(value):
		if value != chef:
			chef = value
			queue_redraw()
var _shown := ""
var _portrait: Texture2D  # kept here, because a picture only used while drawing is gone right after

@onready var _info: Label = $"../Info"


func _process(_delta: float) -> void:
	if _info.text != _shown:
		_shown = _info.text
		queue_redraw()


func _draw() -> void:
	_portrait = load("res://art/portraits/%s.png" % chef)
	draw_rect(Rect2(PORTRAIT_AT, Vector2(66, 66)), BACK)
	draw_texture(_portrait, (PORTRAIT_AT + Vector2(33.0 - _portrait.get_width() / 2.0, 65.0 - _portrait.get_height())).round())
	var from := 0
	for line in _info.text.split("\n"):
		for word: String in ICONS:
			if line.begins_with(word):
				var letter := _info.get_character_bounds(from)
				var icon: Texture2D = ICONS[word]
				draw_texture(icon, (_info.position + Vector2(-13.0, letter.get_center().y) - icon.get_size() / 2.0).round())
		from += line.length() + 1
