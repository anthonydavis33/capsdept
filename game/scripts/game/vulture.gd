extends "res://scripts/game/enemy.gd"
## Flies circles around you, dives at where you stand and then sits there for a moment. Whenever
## something edible lies on the floor it goes for that instead, and every meal makes it bigger and
## stronger. Pick things up during the fight. It drops all it ate.

const HEIGHT := 26.0
const FLOOR_HALF := Vector2(18.0, 9.0) * 32.0
const REACHED := 10.0

var _around := INF  # its place on the circle, starting from wherever it is
var _turn_way := 1.0 if randf() < 0.5 else -1.0
var _from := Vector2.ZERO
var _spot := Vector2.ZERO
var _has_hit := false
var _prey: Node2D  # a pickup
var _eating := false
var _height := HEIGHT


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _look_for_food():
				_fly_to(_prey.global_position, delta)
				if global_position.distance_to(_prey.global_position) <= REACHED:
					state = State.OPEN
					_eating = true
					_state_left = _stats.eat_seconds
				return
			if _around == INF:
				_around = target.global_position.angle_to_point(global_position)
			_around += _stats.circle_turn * _turn_way * delta
			_fly_to(target.global_position + Vector2.from_angle(_around) * Data.pixels(_stats.circle), delta)
			if _cooldown <= 0.0:
				_aim(to_target)
		State.WINDUP:
			_show_way()
			if _state_left <= 0.0:
				Feel.sound("dash", 1.3)
				state = State.ROLL
				_has_hit = false
		State.ROLL:
			_dive(delta)
		State.OPEN:
			if _eating and not _is_food(_prey):
				_take_off()  # you were faster
			elif _state_left <= 0.0:
				if _eating:
					_eat()
				_take_off()


func _is_food(thing: Variant) -> bool:
	return is_instance_valid(thing) and not thing.is_queued_for_deletion() and thing.count > 0


func _look_for_food() -> bool:
	if eaten.size() >= int(_stats.most_eaten):
		return false
	if _is_food(_prey):
		return true
	_prey = null
	for food: Node2D in find_food.call():
		if _prey == null or global_position.distance_to(food.global_position) < global_position.distance_to(_prey.global_position):
			_prey = food
	return _prey != null


func _fly_to(spot: Vector2, delta: float) -> void:
	var middle: Vector2 = target.room_centre
	spot = spot.clamp(middle - FLOOR_HALF, middle + FLOOR_HALF)
	velocity = (spot - global_position).limit_length(_speed() * 0.1) / 0.1
	_turn_towards(velocity, _stats.turn_speed, delta)


func _aim(to_target: Vector2) -> void:
	state = State.WINDUP
	_state_left = _stats.windup
	facing = to_target.normalized()
	_from = global_position
	_spot = target.global_position
	marker.radius = Data.pixels(_stats.swoop_radius)
	marker.color = WARN_COLOR
	_show_way()


func _show_way() -> void:
	marker.global_position = global_position
	marker.rotation = global_position.angle_to_point(_spot)
	marker.lane = global_position.distance_to(_spot) + marker.radius


## It only gets down to you at the end.
func _dive(delta: float) -> void:
	var speed: float = Data.pixels(_stats.swoop_speed)
	velocity = (_spot - global_position).limit_length(speed * delta) / delta
	if not _has_hit and _height <= HEIGHT * 0.6:
		for victim in _fighters_in(global_position, Data.pixels(_stats.swoop_radius), PLAYER_LAYER):
			_has_hit = true
			victim.take_hit(Hit.new(_power()))
	if global_position.distance_to(_spot) <= 2.0:
		velocity = Vector2.ZERO
		_eating = false
		state = State.OPEN
		_state_left = _stats.land_seconds


func _power() -> float:
	return roundf(_damage * (1.0 + _stats.damage_per_meal * eaten.size()))


func _eat() -> void:
	eaten.append(_prey.item)
	_prey.count = 0
	_prey.queue_free()
	Feel.sound("hit", 0.6)
	announced.emit("The vulture ate a %s." % Data.item_name(eaten.back()))
	vitals.heal(vitals.max_health * _stats.heal_per_meal)
	_set_size(_size * (1.0 + _stats.size_per_meal * eaten.size()))


func _take_off() -> void:
	_eating = false
	_prey = null
	state = State.CHASE
	_cooldown = maxf(_cooldown, _stats.attack_interval)
	_around = target.global_position.angle_to_point(global_position)


## In the air nothing is in its way.
func _make_room() -> void:
	if state in [State.CHASE, State.WINDUP, State.ROLL]:
		collision_mask = 0
	else:
		super()
		velocity = Vector2.ZERO


func is_weak() -> bool:
	return state == State.OPEN


func progress() -> float:
	return 1.0 - _state_left / _stats.eat_seconds if _eating and state == State.OPEN else -1.0


func pips() -> int:
	return eaten.size()


func _update_vitals(delta: float) -> void:
	super(delta)
	var goal := HEIGHT
	if state == State.OPEN:
		goal = 0.0
	elif state == State.ROLL:
		goal = HEIGHT * clampf(global_position.distance_to(_spot) / maxf(_from.distance_to(_spot), 1.0), 0.0, 1.0)
	_height = move_toward(_height, goal, HEIGHT * delta / 0.12)
	sprite.position.y = -_height + 2.0 * sin(Time.get_ticks_msec() / 160.0) * _height / HEIGHT


func _move() -> String:
	match state:
		State.ROLL:
			return "dive"
		State.OPEN:
			return "eat" if _eating else "idle"
	return "fly"


func _move_share(move: String) -> float:
	return clampf(1.0 - global_position.distance_to(_spot) / maxf(_from.distance_to(_spot), 1.0), 0.0, 1.0) if move == "dive" else super(move)


func debug_text() -> String:
	return super() + "\nAte %d" % eaten.size()
