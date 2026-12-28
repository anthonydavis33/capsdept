extends Node2D
## Lightning strikes a second time, where you were when it first hit you. Step away from the mark.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const SHOWN := 0.18
const TALL := 260.0

var _target: Node2D
var _damage: float
var _time := 0.0
var _marker := SwingMarker.new()
var _way := PackedVector2Array()
var _color := Color(str(Data.elements.kinds.lightning.color))


## Call before adding it to the tree.
func setup(target: Node2D, damage: float) -> void:
	_target = target
	_damage = damage


func _ready() -> void:
	add_to_group("shots")
	_marker.radius = Data.pixels(Data.elements.bolt.radius)
	_marker.color = Color(_color, 0.45)
	_marker.share = 0.0
	_marker.z_index = -1
	add_child(_marker)
	for i in 9:
		_way.append(Vector2(randf_range(-14.0, 14.0) if i > 0 else 0.0, -TALL * i / 8.0))


func _physics_process(delta: float) -> void:
	var before := _time
	_time += delta
	var seconds: float = Data.elements.bolt.seconds
	_marker.share = minf(_time / seconds, 1.0)
	if before < seconds and _time >= seconds:
		_marker.visible = false
		Feel.sound("explode", 1.8)
		if is_instance_valid(_target) and global_position.distance_to(_target.global_position) <= Data.pixels(Data.elements.bolt.radius):
			_target.take_hit(Hit.new(_damage).of("lightning", true))
	if _time > seconds + SHOWN:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _time >= Data.elements.bolt.seconds:
		draw_polyline(_way, Color(_color, 0.5), 9.0)
		draw_polyline(_way, Color.WHITE, 3.0)
