extends "res://scripts/game/enemy.gd"
## Keeps its distance and lobs juice over everything: one at you, and one where you're heading.
## Crates don't help, so leave the marked spots. The puddles sting for a while.

const Bomb := preload("res://scripts/game/bomb.gd")
const Flame := preload("res://scripts/game/flame.gd")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const DRAWN := 5.0 / 7.0  # of its throw, when it lets go
const THROW_SECONDS := 0.3
const FLOOR_HALF := Vector2(18.0, 9.0) * 32.0
const JUICE := Color(0.85, 0.85, 0.1, 0.6)
const JUICE_INSIDE := Color(1.0, 1.0, 0.55, 0.7)

var _since_throw := THROW_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	_turn_towards(to_target, _stats.turn_speed, delta)
	if state == State.CHASE:
		if to_target.length() < Data.pixels(_stats.keep_away):
			velocity = _way_from(target.global_position) * _speed()
		elif to_target.length() > Data.pixels(_stats.attack_range):
			velocity = global_position.direction_to(find_way.call(global_position, target.global_position)) * _speed()
		if _cooldown <= 0.0 and to_target.length() <= Data.pixels(_stats.attack_range):
			state = State.WINDUP
			_state_left = _stats.windup
			marker.radius = 0.0
	elif state == State.WINDUP:
		if _state_left <= 0.0:
			_since_throw = 0.0
			state = State.CHASE
			_cooldown = _stats.attack_interval
			_lob(target.global_position, 0.0)
			if target.velocity != Vector2.ZERO:
				_lob(target.global_position + target.velocity * _stats.flight_seconds, _stats.second_after)


func _update_vitals(delta: float) -> void:
	_since_throw += delta
	super(delta)


func _move() -> String:
	return "throw" if state == State.WINDUP or _since_throw < THROW_SECONDS else super()


func _move_share(move: String) -> float:
	if move != "throw":
		return super(move)
	return _windup_share() * DRAWN * 0.99 if state == State.WINDUP else lerpf(DRAWN, 1.0, _since_throw / THROW_SECONDS)


func _lob(spot: Vector2, later: float) -> void:
	Feel.sound("throw", 1.2)
	var middle: Vector2 = target.room_centre
	var juice: Bomb = BOMB_SCENE.instantiate()
	juice.position = spot.clamp(middle - FLOOR_HALF, middle + FLOOR_HALF)
	# A static function, so it still works if the Lemon is gone by the time this lands.
	juice.setup(global_position + Vector2(0, -36), _stats.flight_seconds + later, Data.pixels(_stats.splash_radius), _splash.bind(target, _damage, _stats))
	target.get_parent().add_child(juice)
	juice.get_node("Sprite").texture = Data.icon("lemon")
	juice.get_node("Sprite").scale = Vector2.ONE * 0.8


static func _splash(centre: Vector2, who: Node2D, damage: float, rules: Dictionary) -> void:
	Feel.sound("explode", 1.6)
	if not is_instance_valid(who):
		return
	if who.global_position.distance_to(centre) <= Data.pixels(rules.splash_radius):
		who.take_hit(Hit.new(damage))
	var puddle := Flame.new()
	puddle.setup(who, roundf(damage * rules.puddle_damage), Data.pixels(rules.puddle_radius), 0.4, rules.puddle_seconds)
	puddle.outside = JUICE
	puddle.inside = JUICE_INSIDE
	puddle.position = centre
	who.get_parent().add_child(puddle)
