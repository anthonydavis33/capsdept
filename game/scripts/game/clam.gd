extends "res://scripts/game/enemy.gd"
## Never moves, and nothing gets through while it's shut. It opens to spit a big pearl that
## bounces off walls, and stays open for a moment. So be in reach when it opens.

const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const SHUT_ART := preload("res://art/characters/clam.png")
const OPEN_ART := preload("res://art/characters/clam_open.png")
const PEARL_RADIUS := 9.0
const PEARL_COLOR := Color(1.3, 1.2, 1.6)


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
	pearl.modulate = PEARL_COLOR
	pearl.position = position
	get_parent().add_child(pearl)


func _blocks(_hit: Hit) -> bool:
	return not _is_open()


## Too heavy to push, also by others.
func _make_room() -> void:
	velocity = Vector2.ZERO


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.texture = OPEN_ART if _is_open() else SHUT_ART


func debug_text() -> String:
	return super() + ("\nOpen" if _is_open() else "")
