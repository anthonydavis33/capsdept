extends "res://scripts/game/enemy.gd"
## Spins up a wind that drags you in and bends every shot that passes, the closer the more. Walk
## against it, and aim beside it or wait until it's out of breath. Touching it hurts.

const Shot := preload("res://scripts/game/shot.gd")
const WIND := Color(1.0, 0.97, 0.88, 0.9)
const WIND_EDGE := Color(0.35, 0.16, 0.05, 0.55)
const WIND_WARN := Color(1.0, 0.6, 0.1, 0.13)
const WIND_FOG := Color(0.95, 0.85, 0.65, 0.4)
const CORE := Color(1.0, 0.35, 0.1, 0.45)
const ARMS := 5
const SLUMP_SECONDS := 0.5

var _spun := 0.0  # its arms of wind
var _turns := 0.0  # itself
var _wind := SwingMarker.new()
var _core := SwingMarker.new()


func _ready() -> void:
	super()
	_wind.style = SwingMarker.FOG
	_wind.color = WIND_FOG
	_core.color = CORE
	for area: SwingMarker in [_wind, _core]:
		area.z_index = -1
		area.visible = false
		add_child(area)


func is_blowing() -> bool:
	return state == State.OPEN


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				Feel.sound("dash", 0.6)
				state = State.WINDUP
				_state_left = _stats.windup
				marker.radius = Data.pixels(_stats.wind_radius)
				marker.color = WIND_WARN
		State.WINDUP:
			if _state_left <= 0.0:
				state = State.OPEN
				_state_left = _stats.spin_seconds
		State.OPEN:
			velocity = to_target.normalized() * Data.pixels(_stats.spin_speed)
			_blow(to_target, delta)
			if _state_left <= 0.0:
				state = State.DIZZY
				_state_left = _stats.tired_seconds
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _blow(to_target: Vector2, delta: float) -> void:
	var reach: float = Data.pixels(_stats.wind_radius)
	if to_target.length() <= reach and to_target.length() > BODY_RADIUS and target.has_method("pull"):
		target.pull(-to_target.normalized() * Data.pixels(_stats.pull_speed))
	for victim in _fighters_in(global_position, Data.pixels(_stats.core_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))
	for shot in get_tree().get_nodes_in_group("shots"):
		if shot is Shot and not shot.is_queued_for_deletion():
			var distance := global_position.distance_to(shot.global_position)
			if distance < reach:
				shot.steer(deg_to_rad(lerpf(_stats.bend_degrees[1], _stats.bend_degrees[0], distance / reach)) * delta)


func _update_vitals(delta: float) -> void:
	super(delta)
	if state in [State.WINDUP, State.OPEN]:
		_spun += delta * (12.0 if is_blowing() else 5.0)
	_turns += delta * (3.0 if is_blowing() else 1.3)
	sprite.rotation = 0.2 * sin(_state_left * 7.0) if state == State.DIZZY else 0.0
	queue_redraw()


## Always turning, and faster when it blows.
func _move() -> String:
	return "tired" if state == State.DIZZY else "walk"


func _move_share(move: String) -> float:
	return (_stats.tired_seconds - _state_left) / SLUMP_SECONDS if move == "tired" else fmod(_turns, 1.0)


## Arms of wind that show which way shots bend.
func _draw() -> void:
	_wind.visible = state in [State.WINDUP, State.OPEN]
	_core.visible = is_blowing()
	if not _wind.visible:
		return
	var reach := Data.pixels(_stats.wind_radius)
	_wind.radius = reach
	_core.radius = Data.pixels(_stats.core_radius)
	var color := WIND
	if state == State.WINDUP:
		color.a *= 1.0 - _state_left / _stats.windup
	for i in ARMS:
		var points := PackedVector2Array()
		for step in 13:
			var share := step / 12.0
			points.append(Vector2.from_angle(_spun * 0.25 + TAU * i / ARMS - share * 1.6) * lerpf(16.0, reach, share))
		draw_polyline(points, Color(WIND_EDGE, WIND_EDGE.a * color.a), 5.0)
		draw_polyline(points, color, 2.0)
