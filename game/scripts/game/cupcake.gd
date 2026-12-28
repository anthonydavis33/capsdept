extends "res://scripts/game/enemy.gd"
## Throws frosting to whichever friend is hurt the most. It flies slowly, so get in between and it
## heals you instead. With nobody to help it lobs cherries at you.

const Bomb := preload("res://scripts/game/bomb.gd")
const Frosting := preload("res://scripts/game/frosting.gd")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const HAND := Vector2(0, -20)
const RAISED := 0.5  # of its throw, when the frosting flies
const THROW_SECONDS := 0.3

var _friend: Node2D
var _since_throw := THROW_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			_turn_towards(to_target, _stats.turn_speed, delta)
			if to_target.length() < Data.pixels(_stats.keep_away):
				velocity = _way_from(target.global_position) * _speed()
			elif to_target.length() > Data.pixels(_stats.attack_range) or not _is_way_clear():
				velocity = global_position.direction_to(find_way.call(global_position, target.global_position)) * _speed()
			if _cooldown > 0.0:
				return
			_friend = _hurt_friend()
			if _friend != null or to_target.length() <= Data.pixels(_stats.attack_range):
				state = State.WINDUP
				_state_left = _stats.windup
				marker.radius = 0.0
		State.WINDUP:
			if _state_left <= 0.0:
				_throw()
				state = State.CHASE
				_cooldown = _stats.attack_interval


## The one with the smallest share of its health left.
func _hurt_friend() -> Node2D:
	var worst: Node2D = null
	for other: Node2D in get_tree().get_nodes_in_group(ENEMIES):
		if other == self or other.vitals.is_dead() or other.is_queued_for_deletion() or other.vitals.health >= other.vitals.max_health:
			continue
		if global_position.distance_to(other.global_position) > Data.pixels(_stats.friend_reach):
			continue
		if worst == null or other.vitals.health / other.vitals.max_health < worst.vitals.health / worst.vitals.max_health:
			worst = other
	return worst


func _throw() -> void:
	Feel.sound("throw", 1.3)
	_since_throw = 0.0
	if is_instance_valid(_friend) and not _friend.vitals.is_dead():
		var frosting := Frosting.new()
		frosting.setup(global_position, _friend, target, Data.pixels(_stats.frosting_speed), _stats.heals * _health_factor, _stats.heals_you)
		target.get_parent().add_child(frosting)
		return
	var cherry: Bomb = BOMB_SCENE.instantiate()
	cherry.position = target.global_position
	# A static function, so it still works if the Cupcake is gone by the time this lands.
	cherry.setup(global_position + HAND, _stats.flight_seconds, Data.pixels(_stats.splash_radius), _splash.bind(target, _damage, Data.pixels(_stats.splash_radius)))
	target.get_parent().add_child(cherry)
	cherry.get_node("Sprite").texture = Data.icon("strawberry")
	cherry.get_node("Sprite").scale = Vector2.ONE * 0.8


static func _splash(centre: Vector2, who: Node2D, damage: float, radius: float) -> void:
	Feel.sound("explode", 1.5)
	if is_instance_valid(who) and who.global_position.distance_to(centre) <= radius:
		who.take_hit(Hit.new(damage))


func _update_vitals(delta: float) -> void:
	_since_throw += delta
	super(delta)


func _move() -> String:
	return "squeeze" if state == State.WINDUP or _since_throw < THROW_SECONDS else super()


func _move_share(move: String) -> float:
	if move != "squeeze":
		return super(move)
	return _windup_share() * RAISED * 0.99 if state == State.WINDUP else lerpf(RAISED, 1.0, _since_throw / THROW_SECONDS)
