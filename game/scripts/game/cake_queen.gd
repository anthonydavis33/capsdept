extends "res://scripts/game/miniboss.gd"
## Hops on top of you twice. Then she hops to the middle of the room and shows slices of the floor, one lot after the other, and cuts
## them in the same order: remember where it's safe. After that she's out of breath. Once she's
## furious there is one more to remember, and her hops leave frosting that burns.

const Slices := preload("res://scripts/game/slices.gd")
const Flame := preload("res://scripts/game/flame.gd")
const SLAM_COLOR := Color(1.0, 0.45, 0.1, 0.38)
const HEIGHT := 70.0
const SQUASHED := 0.375  # of her hop, when she takes off
const LANDED := 0.75
const KNIFE_DOWN := 0.375  # of her cut
const LAND_SECONDS := 0.25
const SLUMP_SECONDS := 0.45
const FROSTING := Color(0.95, 0.35, 0.6, 0.8)
const FROSTING_INSIDE := Color(1.0, 0.75, 0.88, 0.9)

var _turn := 0
var _hops_left := 0
var _to_middle := false  # to cut the cake there, so no safe slice is all wall
var _spot := Vector2.ZERO
var _slices: Slices
var _since_slam := LAND_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				_turn += 1
				if _turn % 2 == 1:
					_hops_left = int(_stats.hops)
					_aim()
				elif global_position.distance_to(target.room_centre) < Data.TILE_PIXELS:
					_cut_cake()
				else:
					_to_middle = true
					_aim()
		State.WINDUP:
			if _state_left > _stats.locked_seconds and not _to_middle:
				_spot = target.global_position
			facing = to_target.normalized()
			marker.global_position = _spot
			if _state_left <= 0.0:
				Feel.sound("dash", 0.5)
				state = State.ROLL
				_state_left = _stats.hop_seconds
		State.ROLL:
			velocity = (_spot - global_position) / maxf(_state_left, 1.0 / 60.0)
			if _state_left <= 0.0:
				_slam()
		State.DIZZY:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _aim() -> void:
	state = State.WINDUP
	_state_left = _stats.windup
	_spot = target.room_centre if _to_middle else target.global_position
	marker.radius = Data.pixels(_stats.slam_radius)
	marker.color = SLAM_COLOR


func _slam() -> void:
	velocity = Vector2.ZERO
	_since_slam = 0.0
	Feel.crashed()
	for victim in _fighters_in(global_position, Data.pixels(_stats.slam_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))
	if _to_middle:
		_to_middle = false
		_cut_cake()
		return
	if angry:
		_leave_frosting()
	_hops_left -= 1
	if _hops_left > 0:
		_aim()
	else:
		state = State.CHASE
		_cooldown = _stats.attack_interval


func _leave_frosting() -> void:
	var puddle := Flame.new()
	puddle.setup(target, roundf(_damage * 0.4), Data.pixels(_stats.puddle_radius), 0.6, _stats.puddle_seconds)
	puddle.outside = FROSTING
	puddle.inside = FROSTING_INSIDE
	puddle.position = position
	died.connect(puddle.go_out)
	get_parent().add_child(puddle)


## Each safe place overlaps or touches the one before, so you can always make it.
func order(amount: int) -> Array[int]:
	var count := int(_stats.slices)
	var steps: Array[int] = [randi() % count]
	while steps.size() < amount:
		steps.append(posmod(steps.back() + [-2, -1, 1, 2].pick_random(), count))
	return steps


func _cut_cake() -> void:
	Feel.sound("throw", 0.6)
	state = State.OPEN
	var slices := Slices.new()
	_slices = slices
	slices.setup(target, _damage, _stats, order(int(_stats.furious_steps if angry else _stats.steps)), _out_of_breath)
	slices.position = position
	died.connect(slices.queue_free)
	get_parent().add_child(slices)


func _out_of_breath() -> void:
	if not vitals.is_dead():
		state = State.DIZZY
		_state_left = _stats.dizzy_seconds


## Over everything while she hops, and nailed down while she cuts.
func _make_room() -> void:
	if state == State.ROLL:
		collision_mask = 0
	elif state == State.OPEN:
		velocity = Vector2.ZERO
	else:
		super()


func _update_vitals(delta: float) -> void:
	_since_slam += delta
	super(delta)
	if state == State.ROLL:
		sprite.position.y = -HEIGHT * sin(PI * clampf(_state_left / _stats.hop_seconds, 0.0, 1.0))


## She only stays squashed for a moment, as she may already get ready for the next hop.
func _move() -> String:
	if state == State.DIZZY:
		return "slump"
	if state in [State.WINDUP, State.ROLL] or _since_slam < LAND_SECONDS:
		return "hop"
	return "cut" if state == State.OPEN and is_instance_valid(_slices) and _slices.cut_share(KNIFE_DOWN) >= 0.0 else "glide"


func _move_share(move: String) -> float:
	if move == "slump":
		return (_stats.dizzy_seconds - _state_left) / SLUMP_SECONDS
	if move == "cut":
		return _slices.cut_share(KNIFE_DOWN)
	if move != "hop":
		return super(move)
	if _since_slam < LAND_SECONDS:
		return lerpf(LANDED, 1.0, _since_slam / LAND_SECONDS)
	return _windup_share() * SQUASHED * 0.99 if state == State.WINDUP else lerpf(LANDED, SQUASHED, _state_left / _stats.hop_seconds) * 0.99
