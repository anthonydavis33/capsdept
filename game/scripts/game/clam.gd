extends "res://scripts/game/enemy.gd"
## Never moves, and nothing gets through while it's shut. It opens to spit a big pearl that
## bounces off walls, and stays open for a moment. So be in reach when it opens.

const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const GAPE_SECONDS := 0.25
const PEARL_RADIUS := 9.0

var _gape := 0.0  # how far open it looks


func _is_open() -> bool:
	return state == State.WINDUP or state == State.OPEN


func _act(to_target: Vector2, _delta: float) -> void:
	facing = to_target.normalized()
	match state:
		State.CHASE:
			if _cooldown <= 0.0:
				state = State.WINDUP
				_state_left = _stats.windup
				marker.radius = PEARL_RADIUS
				marker.lane = Data.pixels(_stats.shown_length)
				marker.color = WARN_COLOR
		State.WINDUP:
			if _state_left > _stats.locked_seconds:
				marker.rotation = facing.angle()
			if _state_left <= 0.0:
				_spit(Vector2.from_angle(marker.rotation))
				state = State.OPEN
				_state_left = _stats.open_seconds
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _spit(direction: Vector2) -> void:
	Feel.sound("throw", 0.6)
	var pearl: Shot = SHOT_SCENE.instantiate()
	pearl.setup(self, direction, Hit.new(_damage), _stats.pearl_speed, _stats.pearl_range, PLAYER_LAYER)
	pearl.bounces = int(_stats.pearl_bounces)
	pearl.radius = PEARL_RADIUS
	pearl.texture = preload("res://art/effects/pearl.png")
	pearl.position = position
	get_parent().add_child(pearl)


func _blocks(_hit: Hit) -> bool:
	return not _is_open()


## Too heavy to push, also by others.
func _make_room() -> void:
	velocity = Vector2.ZERO


func _update_vitals(delta: float) -> void:
	if not is_frozen():
		_gape = move_toward(_gape, 1.0 if _is_open() else 0.0, delta / GAPE_SECONDS)
	super(delta)


func _move() -> String:
	return "open" if _gape > 0.0 else super()


func _move_share(move: String) -> float:
	return _gape if move == "open" else super(move)


func debug_text() -> String:
	return super() + ("\nOpen" if _is_open() else "")
