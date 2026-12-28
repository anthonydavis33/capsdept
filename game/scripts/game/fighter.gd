extends CharacterBody2D
## What the player, enemies and the dummy share: health, being hit and pushed, swings and debug text.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Vitals := preload("res://scripts/core/vitals.gd")

const WORLD_LAYER := 1
const PLAYER_LAYER := 2
const ENEMY_LAYER := 4
const ENEMY_WALL_LAYER := 8  # only stops enemies
const LEDGE_LAYER := 16  # the edge of high ground, which stops anyone who walks
const Feel := preload("res://scripts/game/feel.gd")
const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const DIRECTIONS := 8
const SOLES := 11.0  # how far below its position a chef's feet are drawn
const OVERLAP_RADIUS := 10.0  # a bit less than a body, so only touching doesn't count
const FLASH := Color(3.0, 3.0, 3.0)
const FLASH_SECONDS := 0.1
const PUSH_SECONDS := 0.15

signal died

var vitals: Vitals
var facing := Vector2.RIGHT
var _flash := 0.0
var _push_velocity := Vector2.ZERO
var _push_left := 0.0
var _staggered := false  # a heavy push stops all other movement
var _last_hit: Hit  # the one landing now, or null
var _step := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var marker: SwingMarker = get_node_or_null("SwingMarker")


func _start(max_health: float) -> void:
	vitals = Vitals.new(max_health)
	vitals.hurt.connect(_on_hurt_by)
	vitals.died.connect(_on_vitals_died)


func _on_vitals_died() -> void:
	died.emit()


func _on_hurt_by(amount: float) -> void:
	_flash = FLASH_SECONDS
	if _last_hit == null:  # burning, poison
		Feel.number(self, amount, effect_color(vitals.active_effects(), Color.WHITE), 14)


## What a hit looks and sounds like. The player has their own.
func _react(hit: Hit, damage: float) -> void:
	Feel.landed(self, damage, hit)


## What kinds of damage a hit does here, adding up to 1 or more. Enemies don't care.
func _shares(_hit: Hit) -> Dictionary:
	return {"blunt": 1.0}


## No hit does more than this.
func _most_at_once() -> float:
	return INF


## Every hit goes through here, whoever it comes from. Returns the damage done.
func take_hit(hit: Hit) -> float:
	_last_hit = hit
	var done := vitals.damage(hit.damage, _shares(hit), _most_at_once())
	_last_hit = null
	_react(hit, done)
	for effect in hit.effects:
		vitals.apply_effect(effect, hit.lasting)
	var heavy: bool = hit.weight >= Data.feel.heavy_from_weight
	if hit.push != Vector2.ZERO and (heavy or not _staggered or _push_left <= 0.0):
		_push_velocity = hit.push / PUSH_SECONDS
		_push_left = PUSH_SECONDS
		_staggered = heavy
	return done


## Hits someone, and heals this fighter if the hit carries Heal.
func deal(hit: Hit, victim: Node2D) -> void:
	var done: float = victim.take_hit(hit)
	if "heal" in hit.effects:
		vitals.heal(done * Data.balance.effects.heal.share_of_damage)


func _update_vitals(delta: float) -> void:
	vitals.tick(delta)
	_flash = maxf(_flash - delta, 0.0)
	_push_left = maxf(_push_left - delta, 0.0)
	sprite.modulate = FLASH if _flash > 0.0 else effect_color(vitals.active_effects(), Color.WHITE)
	# A small hop while walking, until there are real animations.
	_step = _step + delta if velocity != Vector2.ZERO else 0.0
	sprite.position.y = -absf(sin(_step * 14.0)) * 3.0
	if sprite.hframes == DIRECTIONS:
		sprite.frame = direction_frame(facing)
	elif absf(facing.x) > 0.1:
		sprite.flip_h = facing.x < 0.0


## Character sheets hold 8 directions, clockwise from right.
static func direction_frame(direction: Vector2) -> int:
	return posmod(roundi(direction.angle() / TAU * DIRECTIONS), DIRECTIONS)


## Puts a chef on a sprite. The rows of the sheet below the first one are its animations.
static func dress(on: Sprite2D, chef: String) -> void:
	on.frame = 0
	on.texture = Data.chef_art(chef)
	on.hframes = DIRECTIONS
	on.vframes = 1
	for move: Dictionary in Data.moves.get(chef, {}).values():
		on.vframes += int(move.frames)
	on.offset.y = SOLES + Data.moves.below_feet.get(chef, 0) - on.texture.get_height() / on.vframes / 2.0


## The picture of an animation in a direction. `share` goes from 0 to 1. Chefs without it stand still.
static func move_frame(chef: String, move: String, share: float, direction: Vector2) -> int:
	var moves: Dictionary = Data.moves.get(chef, {})
	if not moves.has(move):
		return direction_frame(direction)
	var count := int(moves[move].frames)
	return (int(moves[move].row) + clampi(int(share * count), 0, count - 1)) * DIRECTIONS + direction_frame(direction)


func is_stunned() -> bool:
	return false


## The row of its sheet that says how tall it is, for what is shown above its head.
func head_row() -> int:
	return 0


## The newest effect's colour.
static func effect_color(effects: Array[String], otherwise: Color) -> Color:
	return otherwise if effects.is_empty() else Color(str(Data.balance.effects[effects.back()].color))


func _turn_towards(direction: Vector2, speed: float, delta: float) -> void:
	if direction != Vector2.ZERO:
		facing = Vector2.from_angle(lerp_angle(facing.angle(), direction.angle(), minf(speed * delta, 1.0)))


## Enemies this fighter is standing in. The physics engine would shove it out, even into a wall,
## so whoever moves must ignore the enemy layer until this is empty.
func _enemies_inside() -> Array[Node2D]:
	var shape := CircleShape2D.new()
	shape.radius = OVERLAP_RADIUS
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform.origin = global_position
	query.collision_mask = ENEMY_LAYER
	query.exclude = [get_rid()]
	var found: Array[Node2D] = []
	for result in get_world_2d().direct_space_state.intersect_shape(query):
		found.append(result.collider)
	return found


## Everyone on a layer inside a circle, except behind walls and crates.
func _fighters_in(centre: Vector2, radius: float, layer: int) -> Array[Node2D]:
	return _fighters_seen_from(global_position, centre, radius, layer)


func _fighters_seen_from(eyes: Vector2, centre: Vector2, radius: float, layer: int) -> Array[Node2D]:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform.origin = centre
	query.collision_mask = layer
	var space := get_world_2d().direct_space_state
	var found: Array[Node2D] = []
	for result in space.intersect_shape(query):
		var other: Node2D = result.collider
		var sight := PhysicsRayQueryParameters2D.create(eyes, other.global_position, WORLD_LAYER)
		if space.intersect_ray(sight).is_empty():
			found.append(other)
	return found


func _debug_lines(speed: float, damage: String, attack_effects: Array[String]) -> String:
	var health := "Health %d / %d" % [ceili(vitals.health), roundi(vitals.max_health)]
	if vitals.shield > 0.0:
		health += "  Shield %d" % ceili(vitals.shield)
	var lines: Array[String] = [health, "Speed %d  Damage %s" % [roundi(speed), damage]]
	if not attack_effects.is_empty():
		lines.append("Attacks: " + _effect_names(attack_effects))
	if not vitals.active_effects().is_empty():
		lines.append("On it: " + _effect_names(vitals.active_effects()))
	return "\n".join(lines)


func _effect_names(effects: Array[String]) -> String:
	var names: Array[String] = []
	for effect in effects:
		var stacks := vitals.stacks(effect)
		names.append(Data.balance.effects[effect].name + (" x%d" % stacks if stacks > 1 else ""))
	return ", ".join(names)
