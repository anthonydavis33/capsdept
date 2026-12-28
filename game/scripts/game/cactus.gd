extends "res://scripts/game/enemy.gd"
## Throws rows of seeds that grow into small cacti, first behind you, then at your sides, then
## straight at you. They block the way but break easily, so keep a way out open. They go with it.

const Bomb := preload("res://scripts/game/bomb.gd")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const FLOOR_HALF := Vector2(18.0, 9.0) * 32.0
const SOLID_RADIUS := 9.0
const SEED := 0.6
const DRAWN := 0.5  # of its throw, when the seeds fly
const THROW_SECONDS := 0.35

var grown: Array[Node2D] = []  # the oldest first
var _turn := 0
var _since_throw := THROW_SECONDS


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _approach(to_target, delta):
				state = State.WINDUP
				_state_left = _stats.windup
				marker.radius = 0.0
		State.WINDUP:
			if _state_left <= 0.0:
				_sow(to_target)
				_turn += 1
				state = State.CHASE
				_cooldown = _stats.attack_interval


func _update_vitals(delta: float) -> void:
	_since_throw += delta
	super(delta)


func _move() -> String:
	return "throw" if state == State.WINDUP or _since_throw < THROW_SECONDS else super()


func _move_share(move: String) -> float:
	if move != "throw":
		return super(move)
	return _windup_share() * DRAWN * 0.99 if state == State.WINDUP else lerpf(DRAWN, 1.0, _since_throw / THROW_SECONDS)


## Where the next row goes, in the world. Always around where you are now.
func row_spots(to_target: Vector2) -> Array[Vector2]:
	var way := to_target.normalized()
	var gap := Data.pixels(_stats.row_gap)
	var spots: Array[Vector2] = []
	if _turn % 4 == 3:
		for i in int(_stats.line):
			spots.append(target.global_position - way * gap * (i - 1))
		return spots
	var side: Vector2 = [way, way.orthogonal(), -way.orthogonal()][_turn % 4]
	for i in int(_stats.row):
		spots.append(target.global_position + side * Data.pixels(_stats.beside) + side.orthogonal() * gap * (i - (_stats.row - 1) / 2.0))
	return spots


func _sow(to_target: Vector2) -> void:
	Feel.sound("throw", 0.9)
	_since_throw = 0.0
	for spot in row_spots(to_target):
		if _is_free(spot):
			var seed_shot: Bomb = BOMB_SCENE.instantiate()
			seed_shot.position = spot
			# A static function, so it still works if the Cactus is gone by the time this lands.
			seed_shot.setup(global_position + Vector2(0, -20), _stats.flight_seconds, Data.pixels(_stats.seed_radius), _grow.bind(get_instance_id(), target, _damage))
			target.get_parent().add_child(seed_shot)
			seed_shot.get_node("Sprite").texture = Data.icon("prickly_pear")
			seed_shot.get_node("Sprite").scale = Vector2.ONE * SEED


func _is_free(spot: Vector2) -> bool:
	var from_middle: Vector2 = spot - target.room_centre
	if absf(from_middle.x) > FLOOR_HALF.x or absf(from_middle.y) > FLOOR_HALF.y or global_position.distance_to(spot) < BODY_RADIUS * 2.0:
		return false
	for other in grown:
		if is_instance_valid(other) and other.global_position.distance_to(spot) < BODY_RADIUS * 1.5:
			return false
	var shape := CircleShape2D.new()
	shape.radius = SOLID_RADIUS
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform.origin = spot
	query.collision_mask = WORLD_LAYER
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


static func _grow(centre: Vector2, id: int, who: Node2D, damage: float) -> void:
	var cactus: Node2D = instance_from_id(id)
	if cactus == null or cactus.vitals.is_dead() or not is_instance_valid(who):
		return
	if who.global_position.distance_to(centre) <= Data.pixels(cactus._stats.seed_radius):
		who.take_hit(Hit.new(damage))
	cactus.add_small(centre)


func add_small(spot: Vector2) -> void:
	grown.assign(grown.filter(func(other: Variant) -> bool: return is_instance_valid(other) and not other.is_queued_for_deletion()))
	if grown.size() >= int(_stats.most_grown):
		grown.pop_front().wither()
	var small: Node2D = spawn.call("cactling", spot)
	died.connect(small.wither)
	grown.append(small)
