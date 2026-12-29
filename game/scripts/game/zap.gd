extends Node2D
## Lightning from one enemy to the next. Only a picture.

const SHOWN := 0.16

var _way := PackedVector2Array()
var _color: Color
var _left := SHOWN


## Call before adding it to the tree. From and to are where it starts and ends.
func setup(from: Vector2, to: Vector2, color: Color) -> void:
	_color = color
	var steps := maxi(int(from.distance_to(to) / 14.0), 2)
	var aside := from.direction_to(to).orthogonal()
	for i in steps + 1:
		_way.append(from.lerp(to, float(i) / steps) + aside * (randf_range(-7.0, 7.0) if i > 0 and i < steps else 0.0))


func _ready() -> void:
	add_to_group("shots")
	z_index = 2


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
	modulate.a = maxf(_left / SHOWN, 0.0)


func _draw() -> void:
	draw_polyline(_way, Color(_color, 0.45), 7.0)
	draw_polyline(_way, Color.WHITE, 2.0)
