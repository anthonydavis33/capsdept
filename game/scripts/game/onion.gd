extends "res://scripts/game/enemy.gd"
## Plants itself and sends a ring of slow shots in every direction, so you slip through the gaps.
## It has layers. Losing one sets off a ring at once and leaves it smaller and faster, so you
## decide when to break the next one, and from how far away.

const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const SHOT_COLOR := Color(1.0, 0.35, 0.45)
const SQUEEZED := 5.0 / 8.0  # of its burst, when the shots fly
const BURST_SECONDS := 0.3

var layers: int
var _winding := 1.0  # how long the current wind-up takes
var _since_ring := BURST_SECONDS
var _aim := 0.0  # one shot of the ring goes this way


func _ready() -> void:
	super()
	layers = int(_stats.layers)
	_set_size(_layer_size())
	vitals.hurt.connect(_on_hurt)


func _layer_size() -> float:
	return _size * _stats.layer_sizes[int(_stats.layers) - layers]


func _speed() -> float:
	return super() * (1.0 + _stats.speed_per_lost_layer * (int(_stats.layers) - layers))


func _on_hurt(_amount: float) -> void:
	var left := ceili(vitals.health / vitals.max_health * _stats.layers)
	if left >= layers or left <= 0:
		return
	layers = left
	Feel.peeled(sprite, Color(str(_stats.color)))
	_set_size(_layer_size())
	_wind_up(_stats.peel_windup)


func _act(to_target: Vector2, delta: float) -> void:
	if state == State.CHASE:
		if _approach(to_target, delta):
			_wind_up(_stats.windup)
	elif state == State.WINDUP:
		if _state_left <= 0.0:
			_shoot_ring()
			_since_ring = 0.0
			state = State.CHASE
			_cooldown = _stats.attack_interval


func _update_vitals(delta: float) -> void:
	_since_ring += delta
	super(delta)


func _move() -> String:
	return "burst" if state == State.WINDUP or _since_ring < BURST_SECONDS else super()


func _move_share(move: String) -> float:
	if move != "burst":
		return super(move)
	return (1.0 - _state_left / _winding) * SQUEEZED * 0.99 if state == State.WINDUP else lerpf(SQUEEZED, 1.0, _since_ring / BURST_SECONDS)


## The marker shows where each shot will go.
func _wind_up(seconds: float) -> void:
	state = State.WINDUP
	_winding = seconds
	_state_left = seconds
	if is_instance_valid(target):
		_aim = global_position.angle_to_point(target.global_position)
	marker.radius = BODY_RADIUS * 1.6 * _layer_size()
	marker.spokes = int(_stats.shots)
	marker.rotation = _aim
	marker.color = WARN_COLOR


func _shoot_ring() -> void:
	Feel.sound("throw", 0.7)
	for i in int(_stats.shots):
		var shot: Shot = SHOT_SCENE.instantiate()
		var direction := Vector2.from_angle(_aim + TAU * i / _stats.shots)
		shot.setup(self, direction, Hit.new(_damage), _stats.shot_speed, _stats.shot_range, PLAYER_LAYER)
		shot.modulate = SHOT_COLOR
		shot.position = position
		get_parent().add_child(shot)


func pips() -> int:
	return layers


func debug_text() -> String:
	return super() + "\nLayers %d" % layers
