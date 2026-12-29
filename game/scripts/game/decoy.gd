extends "res://scripts/game/fighter.gd"
## A gingerbread you, from Gingerbread. Enemies near it go for it instead, until it's eaten or stale.
## It has everything an enemy could ask of the player.

const DECOYS := "decoys"
const DOUGH := Color(0.85, 0.55, 0.28)
const ICING := Color(1.0, 0.95, 0.88)
const BITTEN := Color(0.35, 0.18, 0.08)
const FADE_SECONDS := 0.5

var room_centre := Vector2.ZERO
var room: Node2D
var run: RefCounted
var _safe_left := 0.0
var _hurt_safe := 0.0
var _player: Node2D
var _left: float
var _bites: int
var _reach: float


## Call before adding it to the tree. Looks like the player does now, but baked.
func setup(player: Node2D, seconds: float, bites: int, reach: float) -> void:
	_player = player
	_left = seconds + FADE_SECONDS
	_bites = bites
	_reach = reach
	position = player.global_position
	room_centre = player.room_centre
	room = player.room
	run = player.run
	collision_layer = PLAYER_LAYER
	collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 12.0
	add_child(shape)
	var picture := Sprite2D.new()
	picture.name = "Sprite"
	for property: String in ["texture", "hframes", "vframes", "frame", "offset"]:
		picture.set(property, player.sprite.get(property))
	add_child(picture)


func _ready() -> void:
	add_to_group("shots")
	add_to_group(DECOYS)
	_start(1.0e9)
	Feel.effect("dust", self, Vector2(0, 10))


## Whoever is busy with an attack finishes it first.
func _physics_process(delta: float) -> void:
	_left -= delta
	_hurt_safe = maxf(_hurt_safe - delta, 0.0)
	if _left <= 0.0:
		_send_back(true)
		queue_free()
		return
	var is_done := _left <= FADE_SECONDS
	if is_done:
		_send_back(false)
	else:
		for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
			if enemy.target == _player and enemy.falls_for_decoys() and enemy.global_position.distance_to(global_position) <= _reach:
				enemy.target = self
	sprite.self_modulate = DOUGH.lerp(BITTEN, _hurt_safe)
	modulate.a = clampf(_left / FADE_SECONDS, 0.0, 1.0)
	queue_redraw()


func _exit_tree() -> void:
	_send_back(true)


func _send_back(everyone: bool) -> void:
	if not is_instance_valid(_player):
		return
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.target == self and (everyone or enemy.falls_for_decoys()):
			enemy.target = _player


## Each hit is a bite, however hard it is.
func take_hit(hit: Hit) -> float:
	if hit.damage <= 0.0 or _hurt_safe > 0.0:
		return 0.0
	_hurt_safe = Data.balance.player.hurt_safe_seconds
	_bites -= 1
	Feel.sound("hit", 0.8)
	Feel.effect("dirt", self, Vector2(0, -8), DOUGH, 0.0, 0.5)
	if _bites <= 0:
		_left = minf(_left, FADE_SECONDS)
	return hit.damage


func pull(_way: Vector2) -> void:
	pass


func fling(_way: Vector2) -> bool:
	return false


func hold(_seconds: float) -> bool:
	return false


func let_go() -> void:
	pass


func is_held() -> bool:
	return false


## Buttons of icing.
func _draw() -> void:
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.45))
	draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 28, ICING, 3.0)
	draw_set_transform(Vector2.ZERO)
	for i in _bites:
		var spot := Vector2((i - (_bites - 1) / 2.0) * 9.0, -58)
		draw_circle(spot, 4.0, BITTEN)
		draw_circle(spot, 2.8, ICING)
