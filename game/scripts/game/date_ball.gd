extends "res://scripts/game/enemy.gd"
## A Scarab's ball on its way to you. Nothing gets through it, but any hit that hurts sends it off
## the other way, where it rolls over enemies instead. It breaks at the first wall.

const SKIN := Color(0.52, 0.27, 0.11)
const DARK := Color(0.2, 0.09, 0.06)
const LIGHT := Color(0.78, 0.47, 0.18)
const BACK := Color(1.0, 0.85, 0.35)  # around one that's on your side
const SPOTS := 4

var is_yours := false
var _maker: int  # the Scarab's instance id
var _way := Vector2.RIGHT
var _grown := 0.5
var _rules: Dictionary  # the Scarab's
var _power := 0.0
var _rolled := 0.0
var _age := 0.0
var _touched: Array[int] = []


static func paint(on: CanvasItem, radius: float, turn: float) -> void:
	var middle := Vector2(0, 8.0 - radius)
	on.draw_circle(middle, radius + 1.5, DARK)
	on.draw_circle(middle, radius, SKIN)
	for i in SPOTS:
		var angle := fposmod(turn + PI * i / SPOTS * 2.0, TAU)
		if angle < PI:  # the others are on the far side
			on.draw_circle(middle + Vector2(radius * 0.45 * sin(i * 2.4), -radius * 0.8 * cos(angle)), radius * 0.16 * sin(angle), DARK)
	on.draw_circle(middle + Vector2(-0.3, -0.35) * radius, radius * 0.28, LIGHT)


## Right after it was spawned.
func roll(maker: Node2D, way: Vector2, size: float, rules: Dictionary, damage: float) -> void:
	_maker = maker.get_instance_id()
	_touched.append(_maker)
	_way = way
	_grown = size
	_rules = rules
	_power = damage
	state = State.ROLL


func _ready() -> void:
	super()
	sprite.visible = false


func _has_bar() -> bool:
	return false


func radius() -> float:
	return Data.pixels(lerpf(_rules.ball_radius[0], _rules.ball_radius[1], _grown))


## The bigger, the harder.
func power() -> float:
	return roundf(_power * lerpf(_rules.least_damage, 1.0, _grown))


func wither() -> void:
	if not is_queued_for_deletion():
		Feel.peeled(sprite, Color(str(_stats.color)))
		left.emit()


func take_hit(hit: Hit) -> float:
	Feel.blocked(self)
	if hit.damage > 0.0 and not is_yours:
		is_yours = true
		_touched.clear()
		_way = hit.push.normalized() if hit.push != Vector2.ZERO else target.global_position.direction_to(global_position)
		_age = 0.0
	return 0.0


func finish(_share: float) -> void:
	pass


func _act(_to_target: Vector2, delta: float) -> void:
	velocity = _way * Data.pixels(_stats.back_speed if is_yours else _stats.speed)
	_age += delta
	_rolled += velocity.length() * delta / radius()
	_grown = minf(_grown + _rules.ball_grows * velocity.length() * delta / Data.TILE_PIXELS, 1.0)
	if _age >= _stats.lives_seconds:
		wither()
		return
	if not is_yours:
		for victim in _fighters_in(global_position, radius(), PLAYER_LAYER):
			victim.take_hit(Hit.new(power()))
		return
	for victim in _fighters_in(global_position, radius(), ENEMY_LAYER):
		if victim == self or victim.get_instance_id() in _touched:
			continue
		_touched.append(victim.get_instance_id())
		if victim.get_instance_id() == _maker:
			victim.get_dizzy()
		var hit := Hit.new(power() * _stats.back_damage)
		hit.push = _way * Data.pixels(_stats.push)
		hit.weight = 0.8
		victim.take_hit(hit)
		if is_queued_for_deletion():
			return  # its Scarab died, so it's gone too


## Only walls stop it.
func _make_room() -> void:
	collision_mask = WORLD_LAYER | ENEMY_WALL_LAYER


func _physics_process(delta: float) -> void:
	super(delta)
	if get_slide_collision_count() > 0 and not is_queued_for_deletion():
		Feel.crashed()
		wither()


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.visible = false
	queue_redraw()


func _draw() -> void:
	if _rules.is_empty():
		return
	if is_yours:
		draw_circle(Vector2(0, 8.0 - radius()), radius() + 4.0, BACK)
	paint(self, radius(), _rolled)
