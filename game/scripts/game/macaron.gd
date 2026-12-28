extends "res://scripts/game/enemy.gd"
## Two of them keep you in the middle, and pull a line of cream tight between them that hurts. When
## one falls the other brings it back after three seconds, so hurt both evenly.

const CREAM := Color(1.0, 0.95, 0.8)
const CREAM_EDGE := Color(0.75, 0.3, 0.75)
const CRUMBS := Color(0.7, 0.3, 0.75, 0.8)
const BACK := Color(0.4, 1.0, 0.5)
const START_APART := 10.0
const BODY := 6.0
const MOST_TURN := 0.9

var other: Node2D
var leads := true  # one of them decides
var is_down := false
var _gone := false
var _angle := 0.0


func _ready() -> void:
	super()
	z_index = 0


func _is_gone() -> bool:
	return _gone


func _has_other() -> bool:
	return is_instance_valid(other) and not other.is_queued_for_deletion() and not other._gone


func _act(to_target: Vector2, delta: float) -> void:
	if leads and other == null and _stats.has("twin"):
		_bring_twin()
	if is_down:
		if not _has_other():
			_fall_apart()
		elif _state_left <= 0.0:
			_get_up()
		return
	facing = to_target.normalized()
	match state:
		State.CHASE:
			_walk(delta)
			if _can_pull() and _cooldown <= 0.0 and leads:
				state = State.WINDUP
				_state_left = _stats.windup
				marker.radius = 0.0
		State.WINDUP:
			_walk(delta)
			if not _can_pull():
				state = State.CHASE
			elif _state_left <= 0.0:
				Feel.sound("swing", 0.6)
				state = State.OPEN
				_state_left = _stats.taut_seconds
		State.OPEN:
			if _can_pull():
				_cut()
			if _state_left <= 0.0 or not _can_pull():
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _bring_twin() -> void:
	other = spawn.call(_stats.twin, global_position + Vector2(START_APART, 0))
	other.other = self
	other.leads = false
	other._angle = PI
	_angle = target.global_position.angle_to_point(global_position)


func _can_pull() -> bool:
	return _has_other() and not other.is_down and global_position.distance_to(other.global_position) <= Data.pixels(_stats.longest)


func is_taut() -> bool:
	return leads and state == State.OPEN and not is_down


## To opposite sides of you. While the cream is tight they stand still.
func _walk(delta: float) -> void:
	if not leads and _has_other() and other.is_taut():
		return
	_angle += _stats.circle_turn * delta
	var angle := _angle
	if not leads and _has_other():
		angle = other._angle + PI
	# Around you, never through you.
	var now := target.global_position.angle_to_point(global_position)
	var goal := _free_spot(now + clampf(angle_difference(now, angle), -MOST_TURN, MOST_TURN))
	if _sees_wall(global_position, goal) != goal:
		goal = find_way.call(global_position, goal)
	velocity = (goal - global_position).limit_length(_speed() * 0.1) / 0.1


## That way from you, closer if there's a wall.
func _free_spot(angle: float) -> Vector2:
	var way := Vector2.from_angle(angle)
	var spot := target.global_position + way * Data.pixels(_stats.beside)
	var end := _sees_wall(target.global_position, spot)
	return spot if end == spot else end - way * BODY_RADIUS * 1.5


## Where a wall is in between, or the end if there's none.
func _sees_wall(from: Vector2, to: Vector2) -> Vector2:
	var found := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, WORLD_LAYER))
	return to if found.is_empty() else found.position


func _cut() -> void:
	var spot := target.global_position
	var near := Geometry2D.get_closest_point_to_segment(spot, global_position, other.global_position)
	if spot.distance_to(near) <= Data.pixels(_stats.line_width) / 2.0 + BODY:
		target.take_hit(Hit.new(_damage))


## Only the last one standing really dies.
func _on_vitals_died() -> void:
	if _has_other() and not other.is_down:
		Feel.peeled(sprite, Color(str(_stats.color)))
		is_down = true
		state = State.OPEN
		_state_left = _stats.back_seconds
		asleep = 0.0
		_frozen_left = 0.0
		collision_layer = 0
		return
	_gone = true
	super()
	if _has_other():
		other._fall_apart()


func _fall_apart() -> void:
	if not _gone:
		_gone = true
		died.emit()


func _get_up() -> void:
	is_down = false
	collision_layer = ENEMY_LAYER
	vitals.health = roundf(vitals.max_health * _stats.back_health)
	state = State.CHASE
	_cooldown = _stats.attack_interval
	Feel.sound("block", 1.5)


func _make_room() -> void:
	if is_down:
		velocity = Vector2.ZERO
	else:
		super()


func is_weak() -> bool:
	return false


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.visible = not is_down
	$Shadow.visible = not is_down
	queue_redraw()


## Both pull, but only the leader knows when.
func _move() -> String:
	var leader := self if leads else other
	if _can_pull() and is_instance_valid(leader) and not is_down and leader.state in [State.WINDUP, State.OPEN]:
		return "pull"
	return super()


func _move_share(move: String) -> float:
	if move != "pull":
		return super(move)
	var leader := self if leads else other
	return leader._windup_share() if leader.state == State.WINDUP else 1.0


func _draw() -> void:
	if is_down:
		for i in 7:
			var spot := Vector2.from_angle(i * 2.4) * (3.0 + i * 1.6)
			draw_circle(Vector2(spot.x, 6.0 + spot.y * 0.5), 3.5, CRUMBS)
		draw_arc(Vector2(0, 6), 18.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - _state_left / _stats.back_seconds), 32, BACK, 3.0)
	elif leads and _can_pull():
		var to := to_local(other.global_position)
		var width: float = Data.pixels(_stats.line_width)
		if state == State.OPEN:
			draw_line(Vector2.ZERO, to, CREAM_EDGE, width + 4.0)
			draw_line(Vector2.ZERO, to, CREAM, width)
		elif state == State.WINDUP:
			draw_line(Vector2.ZERO, to, WARN_COLOR, width)
			draw_line(Vector2.ZERO, to, CREAM, 3.0)
		else:
			draw_line(Vector2.ZERO, to, Color(CREAM, 0.5), 1.5)


func debug_text() -> String:
	return "Back in %.1f" % _state_left if is_down else super()
