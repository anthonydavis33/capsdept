extends Node2D
## A straight jet of steam that walls and crates stop. Whoever makes it turns it and decides what it
## does. Starts at this node.

const Fighter := preload("res://scripts/game/fighter.gd")
const PUFF_GAP := 9.0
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
	draw_line(CHEST, CHEST + way * reach, edge, thickness * 2.0)
	var across := way.orthogonal()
	var along := fmod(_time * 260.0, PUFF_GAP)
	var i := 0
	while along < reach:
		var wave := sin(_time * 11.0 + i * 1.7)
		draw_circle(CHEST + way * along + across * wave * thickness * 0.35, thickness * (0.55 + 0.15 * sin(i * 2.3)), color)
		along += PUFF_GAP
		i += 1
