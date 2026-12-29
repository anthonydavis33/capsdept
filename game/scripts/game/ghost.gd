extends Node2D
## What a dash can leave behind: it stands there and copies your attacks for a while, a moment
## later and with less power. It aims at the same spot as you did. The moment of its form is when it fades.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const COLOR := Color(0.55, 0.75, 1.6, 0.6)
const FADE_SECONDS := 0.4
const GHOSTS := "ghosts"

var power: float = Data.twists.forms.ghost.damage
var is_echo := false  # only repeats one attack, and has no moment
var _attacks: Node
var _left: float
var _waiting: Array[Dictionary] = []  # attacks to copy: {"dish", "goal", "wait"}
var _sprite := Sprite2D.new()


## Call before adding the ghost to the tree. Looks like the player does now.
func setup(attacks: Node, player: Fighter, seconds: float) -> void:
	_attacks = attacks
	_left = seconds
	position = player.global_position
	for property: String in ["texture", "hframes", "vframes", "frame", "offset"]:
		_sprite.set(property, player.sprite.get(property))
	_sprite.modulate = COLOR
	add_child(_sprite)


func _ready() -> void:
	if not is_echo:
		add_to_group(GHOSTS)
	add_to_group("shots")  # cleared along with them


func copy(dish: String, goal: Vector2, wait: float = Data.twists.forms.ghost.delay, plain: bool = false, strength: float = 1.0) -> void:
	_waiting.append({"strength": strength, "dish": dish, "goal": goal, "wait": wait, "plain": plain})


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
		if not is_echo:
			_attacks.flavors.ghost_faded(self)
		return
	_sprite.modulate.a = COLOR.a * minf(_left / FADE_SECONDS, 1.0)
	_do_waiting(delta)


func _do_waiting(delta: float) -> void:
	for attack in _waiting:
		attack.wait -= delta
	while not _waiting.is_empty() and _waiting[0].wait <= 0.0:
		var attack: Dictionary = _waiting.pop_front()
		var aim := global_position.direction_to(attack.goal)
		_sprite.frame = Fighter.direction_frame(aim)
		_attacks.use(attack.dish, self, aim, attack.goal, power * attack.strength, attack.plain)
