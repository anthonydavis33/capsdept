extends "res://scripts/game/miniboss.gd"
## Fans out ink, then drags you towards him and slams everything close. Walk against the pull, hold
## on behind a crate or dash away. After a slam his arms are stuck and he takes extra damage.

const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const INK := preload("res://art/effects/ink.png")
const WHIRL := Color(0.25, 0.6, 0.95, 0.4)
const SLAM := Color(1.0, 0.2, 0.15, 0.5)
const ANGRY_PULL := 1.25
const LAST_WARNING := 0.4
const RAISED := 0.5  # of his slam, when his arms are up
const RAISE_SECONDS := 0.8
const SMASH_SECONDS := 0.25
const GATHERED := 5.0 / 8.0  # of his ink, when it flies
const FLING_SECONDS := 0.3

var _pulling := false
var _turn := 0
var _since_ink := FLING_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				_pulling = _turn % 2 == 1
				_turn += 1
				state = State.WINDUP
				_state_left = _stats.pull_seconds if _pulling else _stats.windup
				_show_attack(to_target)
		State.WINDUP:
			if _pulling:
				_pull(to_target, delta)
			if _state_left <= 0.0 and _pulling:
				_slam()
			elif _state_left <= 0.0:
				_spray()
				state = State.CHASE
				_cooldown = _stats.attack_interval
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _shots() -> int:
	return int(_stats.ink_shots) + (2 if angry else 0)


func _show_attack(to_target: Vector2) -> void:
	marker.rotation = to_target.angle()
	marker.radius = Data.pixels(_stats.slam_radius) if _pulling else 30.0
	marker.color = WHIRL if _pulling else WARN_COLOR
	marker.spokes = 8 if _pulling else _shots()
	marker.fan = TAU if _pulling else deg_to_rad(_stats.ink_degrees)
	if _pulling:
		Feel.sound("dash", 0.5)


func _pull(to_target: Vector2, delta: float) -> void:
	marker.rotation -= 5.0 * delta
	if _state_left <= LAST_WARNING:
		marker.color = SLAM
	if to_target.length() > BODY_RADIUS * 3.0 and target.has_method("pull"):
		target.pull(-to_target.normalized() * Data.pixels(_stats.pull_speed) * (ANGRY_PULL if angry else 1.0))


func _slam() -> void:
	Feel.crashed()
	for victim in _fighters_in(global_position, Data.pixels(_stats.slam_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage * _stats.slam_damage))
	state = State.DIZZY
	_state_left = _stats.dizzy_seconds


func _spray() -> void:
	Feel.sound("throw", 0.6)
	_since_ink = 0.0
	for i in _shots():
		var direction := Vector2.from_angle(marker.rotation + deg_to_rad(_stats.ink_degrees) * (i / (_shots() - 1.0) - 0.5))
		var shot: Shot = SHOT_SCENE.instantiate()
		shot.setup(self, direction, Hit.new(_damage), _stats.ink_speed, _stats.ink_range, PLAYER_LAYER)
		shot.radius = 8.0
		shot.texture = INK
		shot.position = position
		get_parent().add_child(shot)


func _update_vitals(delta: float) -> void:
	_since_ink += delta
	super(delta)


func _move() -> String:
	if state == State.WINDUP:
		return "slam" if _pulling else "ink"
	if state == State.DIZZY:
		return "slam" if _stats.dizzy_seconds - _state_left < SMASH_SECONDS else "stuck"
	return "ink" if _since_ink < FLING_SECONDS else super()


func _move_share(move: String) -> float:
	match move:
		"slam":
			if state == State.WINDUP:
				return minf((_stats.pull_seconds - _state_left) / RAISE_SECONDS, 0.99) * RAISED
			return lerpf(RAISED, 1.0, (_stats.dizzy_seconds - _state_left) / SMASH_SECONDS)
		"ink":
			return _windup_share() * GATHERED * 0.99 if state == State.WINDUP else lerpf(GATHERED, 1.0, _since_ink / FLING_SECONDS)
	return super(move)
