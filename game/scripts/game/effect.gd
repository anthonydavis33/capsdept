extends Sprite2D
## A picture that plays once and is gone: a slash, an impact, dust, an explosion. Only for show, and
## started by feel.gd. What there is, is in data/effects.json, with a strip per effect in art/effects.

const Data := preload("res://scripts/core/data.gd")
const PUFFS := "puffs"

var _seconds: float
var _time := 0.0


## `spot` is in the parent. `middle` in effects.json is the pixel of a frame that goes there.
func setup(id: String, spot: Vector2, paint: Color = Color.WHITE, angle: float = 0.0, size: float = 1.0) -> void:
	var rules: Dictionary = Data.effects[id]
	texture = load("res://art/effects/%s.png" % id)
	hframes = int(rules.frames)
	_seconds = rules.seconds
	centered = false
	offset = -Vector2(rules.middle[0], rules.middle[1])
	position = spot
	modulate = paint
	rotation = angle
	scale = Vector2.ONE * size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(PUFFS)


func _process(delta: float) -> void:
	_time += delta
	if _time >= _seconds:
		queue_free()
	else:
		frame = int(_time / _seconds * hframes)


## The frame of a loop to show at a time, as the part of its strip to draw.
static func loop_frame(id: String, picture: Texture2D, time: float) -> Rect2:
	var rules: Dictionary = Data.effects[id]
	var size := Vector2(picture.get_width() / int(rules.frames), picture.get_height())
	return Rect2(Vector2(size.x * (int(time / rules.seconds * rules.frames) % int(rules.frames)), 0), size)
