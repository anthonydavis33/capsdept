extends "res://scripts/game/enemy.gd"
## Digs after you, and nothing can touch it down there. You see the dirt move, then the floor
## cracks where you stand. It bursts out there and is stuck for a moment, so you choose the place.

const Effect := preload("res://scripts/game/effect.gd")
const MOUND := preload("res://art/effects/mound.png")
const CRACK_COLOR := Color(0.9, 0.4, 0.1, 0.4)
const TRAIL := 5
const TRAIL_GAP := 13.0  # pixels

var _spot := Vector2.ZERO  # where it comes up
var _dug := 0.0  # seconds
var _trail: Array[Vector2] = []


func _ready() -> void:
	super()
	_go_under()


func is_under() -> bool:
	return state != State.OPEN


func _go_under() -> void:
	collision_layer = 0
	_dug = 0.0
	_trail.clear()


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			_dug += delta
			if _approach(to_target, delta):
				_crack(target.global_position)
			elif _dug >= _stats.longest_dig:
				_crack(global_position)
		State.WINDUP:
			# Gets there just before the end.
			velocity = (_spot - global_position) / maxf(_state_left - 0.1, 0.1)
			if _state_left <= 0.0:
				_burst_out()
			marker.global_position = _spot
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval
				_go_under()


func _crack(spot: Vector2) -> void:
	state = State.WINDUP
	_state_left = _stats.windup
	_spot = spot
	marker.radius = Data.pixels(_stats.burst_radius)
	marker.color = CRACK_COLOR


func _burst_out() -> void:
	Feel.sound("explode", 1.4)
	Feel.effect("dirt", self, Vector2(0, 4))
	velocity = Vector2.ZERO
	state = State.OPEN
	_state_left = _stats.stuck_seconds
	collision_layer = ENEMY_LAYER
	for victim in _fighters_in(global_position, Data.pixels(_stats.burst_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))


## Only walls and crates are in the way underground, and out of it, it's stuck.
func _make_room() -> void:
	collision_mask = WORLD_LAYER | ENEMY_WALL_LAYER
	if not is_under():
		velocity = Vector2.ZERO


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.visible = not is_under()
	$Shadow.visible = sprite.visible
	if is_under() and (_trail.is_empty() or _trail[0].distance_to(global_position) >= TRAIL_GAP):
		_trail.push_front(global_position)
		_trail.resize(mini(_trail.size(), TRAIL))
	queue_redraw()


func _draw() -> void:
	if not is_under():
		return
	for i in range(_trail.size() - 1, -1, -1):  # small heaps behind it
		_draw_mound(_trail[i] - global_position, lerpf(0.45, 0.2, float(i) / TRAIL), 0.0)
	_draw_mound(Vector2.ZERO, 0.7, _dug)


func _draw_mound(spot: Vector2, size: float, time: float) -> void:
	var part := Effect.loop_frame("mound", MOUND, time)
	var there := part.size * size
	draw_texture_rect_region(MOUND, Rect2(spot - there * Vector2(0.5, 0.65), there), part)


func _move() -> String:
	return "stuck" if state == State.OPEN else super()


func is_weak() -> bool:
	return state == State.OPEN


func debug_text() -> String:
	return super() + ("" if is_under() else "\nStuck")
