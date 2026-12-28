extends Node2D
## A straight jet of steam that walls and crates stop. Whoever makes it turns it and decides what it
## does. Starts at this node.

const Fighter := preload("res://scripts/game/fighter.gd")
const Effect := preload("res://scripts/game/effect.gd")
const PUFF := preload("res://art/effects/cloud.png")
const PUFF_WIDTH := 66.0  # of the cloud in its picture
const PUFF_GAP := 13.0
const CHEST := Vector2(0, -8)  # drawn a little above the floor

var way := Vector2.RIGHT
var reach := 0.0  # pixels, up to the first wall
var thickness := 14.0  # pixels to each side
var color := Color(1.0, 0.95, 0.9, 0.5)
var edge := Color(1.0, 0.45, 0.25, 0.4)
var _time := 0.0


## Points it, and finds out how far it gets.
func point(direction: Vector2, longest: float) -> void:
	way = direction
	var end := global_position + way * longest
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, end, Fighter.WORLD_LAYER))
	reach = longest if wall.is_empty() else global_position.distance_to(wall.position)
	queue_redraw()


## Whether it touches a body of this size there, with nothing in between.
func touches(spot: Vector2, body: float) -> bool:
	var nearest := Geometry2D.get_closest_point_to_segment(spot, global_position, global_position + way * reach)
	if (spot - global_position).dot(way) < 0.0 or nearest.distance_to(spot) > thickness + body:
		return false
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, spot, Fighter.WORLD_LAYER)).is_empty()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var across := way.orthogonal()
	for layer: Array in [[edge, 1.25, 0.0], [color, 0.9, 0.5]]:
		var paint: Color = Color(layer[0], minf(layer[0].a * 1.7, 1.0))
		var along := fmod(_time * 260.0 + PUFF_GAP * layer[2], PUFF_GAP)
		var i := 0
		while along < reach:
			var wave := sin(_time * 11.0 + i * 1.7) * thickness * 0.3
			var part := Effect.loop_frame("cloud", PUFF, _time * 2.0 + i * 0.31)
			var size: Vector2 = part.size * thickness * 2.0 / PUFF_WIDTH * layer[1] * lerpf(0.6, 1.05, along / maxf(reach, 1.0))
			draw_texture_rect_region(PUFF, Rect2(CHEST + way * along + across * wave - size / 2.0, size), part, paint)
			along += PUFF_GAP
			i += 1
