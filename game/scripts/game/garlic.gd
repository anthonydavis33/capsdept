extends "res://scripts/game/enemy.gd"
## Never attacks. Nothing can hurt other enemies inside its smell, so deal with it first, or push
## them out. It follows its friends and shies away from you. Two of them don't protect each other.

const SMELL_COLOR := Color(0.8, 0.6, 1.0, 0.16)
const EDGE_COLOR := Color(0.85, 0.7, 1.0, 0.7)
const PROTECTORS := "protectors"


func _ready() -> void:
	super()
	add_to_group(PROTECTORS)


func covers(other: Node2D) -> bool:
	if vitals.is_dead() or is_queued_for_deletion() or other.is_in_group(PROTECTORS):
		return false
	return global_position.distance_to(other.global_position) <= Data.pixels(_stats.smell_radius)


func _act(to_target: Vector2, delta: float) -> void:
	var friend := _nearest_friend()
	if to_target.length() < Data.pixels(_stats.keep_away):
		velocity = _way_from(target.global_position) * _speed()
		if friend == null:
			velocity *= _stats.alone_speed
	elif friend != null and global_position.distance_to(friend.global_position) > Data.pixels(_stats.follow_distance):
		velocity = global_position.direction_to(find_way.call(global_position, friend.global_position)) * _speed()
	_turn_towards(velocity if velocity != Vector2.ZERO else to_target, _stats.turn_speed, delta)


func _nearest_friend() -> Node2D:
	var nearest: Node2D = null
	for other: Node2D in get_tree().get_nodes_in_group(ENEMIES):
		if other.is_in_group(PROTECTORS) or other.is_queued_for_deletion():
			continue
		if nearest == null or global_position.distance_to(other.global_position) < global_position.distance_to(nearest.global_position):
			nearest = other
	return nearest


func _draw() -> void:
	var radius := Data.pixels(_stats.smell_radius)
	draw_circle(Vector2.ZERO, radius, SMELL_COLOR)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, EDGE_COLOR, 2.0)
