extends "res://scripts/game/enemy.gd"
## Runs rings around you and leaves the floor burning. Only the fire hurts, and it goes out along
## with the Chili. Now and then it has to stop for breath.

const Flame := preload("res://scripts/game/flame.gd")
const FLAME_GAP := 20.0  # pixels
const TOO_FAR := 1.15  # times its circle, and then it walks around what is in between
const LOOK_AHEAD := 0.6  # radians round the circle

var _turning := 1.0  # which way round
var _last_flame := Vector2.INF


func _ready() -> void:
	super()
	_turning = [-1.0, 1.0].pick_random()


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			var round_you := (-to_target).angle() + _turning * LOOK_AHEAD
			var goal := target.global_position + Vector2.from_angle(round_you) * Data.pixels(_stats.circle_radius)
			if to_target.length() > goal.distance_to(target.global_position) * TOO_FAR and not _is_way_clear():
				goal = find_way.call(global_position, target.global_position)
			var wanted := global_position.direction_to(goal)
			var way := _free_way(wanted)
			if way.dot(wanted) < 0.0:
				_turning = -_turning  # cut off by a wall, so go round the other way
			velocity = way * _speed()
			_turn_towards(velocity, _stats.turn_speed, delta)
			if global_position.distance_to(_last_flame) >= FLAME_GAP:
				_leave_flame()
			if _cooldown <= 0.0:
				velocity = Vector2.ZERO
				state = State.OPEN
				_state_left = _stats.breath_seconds
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval
				_turning = -_turning


func _leave_flame() -> void:
	_last_flame = global_position
	var flame := Flame.new()
	flame.setup(target, _damage, Data.pixels(_stats.flame_radius), _stats.flame_grows, _stats.flame_seconds)
	flame.position = position
	died.connect(flame.go_out)
	get_parent().add_child(flame)


func _move() -> String:
	return "pant" if state == State.OPEN else super()


func is_weak() -> bool:
	return state == State.OPEN


func debug_text() -> String:
	return super() + ("\nOut of breath" if state == State.OPEN else "")
