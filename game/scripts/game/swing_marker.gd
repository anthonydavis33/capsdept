extends Node2D
## Shows on the floor where an attack will land: a circle, a lane or the directions of a ring of
## shots. The ground heats up from the middle, and the glow reaches the edge when the attack lands.

const AREA := preload("res://art/ground_area.gdshader")
const SPOKE_LENGTH := 34.0
const FOG := 1
const POWDER := 2
const PLAIN := 3

static var _embers: ShaderMaterial

var radius := 0.0:
	set(value):
		radius = value
		_update()
var color := Color.WHITE:
	set(value):
		color = value
		_update()
var lane := 0.0:  # length to the right, as wide as the circle
	set(value):
		lane = value
		_update()
var spokes := 0:
	set(value):
		spokes = value
		_arrows.queue_redraw()
var fan := TAU:  # the spokes only cover this much, around the right
	set(value):
		fan = value
		_arrows.queue_redraw()
var share := 1.0:  # how much of the warning is over
	set(value):
		share = value
		_material.set_shader_parameter("share", share)
var style := 0:
	set(value):
		style = value
		_material.set_shader_parameter("style", style)
var _material := ShaderMaterial.new()
var _arrows := Node2D.new()


## Makes anything drawn in a plain color look like ground that glows, for warnings of other shapes.
static func embers() -> ShaderMaterial:
	if _embers == null:
		_embers = ShaderMaterial.new()
		_embers.shader = AREA
		_embers.set_shader_parameter("style", PLAIN)
	return _embers


func _init() -> void:
	_material.shader = AREA
	_material.set_shader_parameter("seed", randf() * 50.0)
	material = _material
	_arrows.draw.connect(_draw_arrows)
	add_child(_arrows)


func _update() -> void:
	_material.set_shader_parameter("radius", radius)
	_material.set_shader_parameter("lane", lane)
	_material.set_shader_parameter("tint", color)
	queue_redraw()
	_arrows.queue_redraw()


func _draw() -> void:
	if radius <= 0.0:
		return
	if lane > 0.0:
		draw_rect(Rect2(0.0, -radius, lane, radius * 2.0), Color.WHITE)
	else:
		draw_rect(Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), Color.WHITE)


## One arrowhead for each shot.
func _draw_arrows() -> void:
	var bright := Color(color.lightened(0.25), minf(color.a * 2.4, 1.0))
	var dark := Color(0.16, 0.05, 0.04, bright.a)
	for i in spokes:
		var way := Vector2.from_angle(TAU * i / spokes if fan >= TAU else fan * (i / (spokes - 1.0) - 0.5))
		var tip := way * (radius + SPOKE_LENGTH)
		var side := way.orthogonal()
		for part: Array in [[dark, 2.0], [bright, 0.0]]:
			_arrows.draw_colored_polygon([tip + way * part[1] * 1.5, tip - way * (13.0 + part[1]) + side * (7.0 + part[1]), tip - way * 9.0, tip - way * (13.0 + part[1]) - side * (7.0 + part[1])], part[0])
		for step: float in [8.0, 16.0]:
			_arrows.draw_rect(Rect2(way * (radius + step) - Vector2.ONE * 1.5, Vector2.ONE * 3.0), bright)
