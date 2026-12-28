extends Node2D
## What mended pages brought back to the kitchen, see `brings` in story.json. Light falls on the
## things of a chapter once it's whole.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const LIGHT := preload("res://art/effects/light.png")
const SHADOW := preload("res://art/props/shadow.png")
const WARM := Color(1.0, 0.82, 0.45, 0.5)
const GROW_SECONDS := 0.5

var _cooking: Cooking
var _things := {}  # recipe -> its sprite


func setup(cooking: Cooking) -> void:
	_cooking = cooking
	name = "Homely"


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	z_index = -1
	_bring(false)
	_cooking.eaten.connect(_bring.bind(true))


## What is there from the start just stands there, and what you see come back grows.
func _bring(grows: bool) -> void:
	for id: String in Data.story.brings:
		if _things.has(id) or not _cooking.known_mixes.has(id):
			continue
		var place: Array = Data.story.brings[id]
		var thing := Sprite2D.new()
		thing.texture = load("res://art/props/%s.png" % place[0])
		thing.offset.y = -thing.texture.get_height() / 2.0
		thing.position = Vector2(place[1], place[2] + 14)
		add_child(thing)
		_things[id] = thing
		if grows:
			thing.scale = Vector2.ZERO
			thing.create_tween().tween_property(thing, "scale", Vector2.ONE, GROW_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _draw() -> void:
	for id: String in _things:
		var wide: float = _things[id].texture.get_width() * 1.1
		draw_texture_rect(SHADOW, Rect2(_things[id].position - Vector2(wide / 2.0, 6), Vector2(wide, 10)), false)
	for chapter: Dictionary in Data.story.chapters:
		if _cooking.mended(chapter.recipes) == chapter.recipes.size():
			for id: String in chapter.recipes:
				draw_texture_rect(LIGHT, Rect2(_things[id].position - Vector2(75, 65), Vector2(150, 100)), false, WARM)
