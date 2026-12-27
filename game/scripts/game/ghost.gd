extends Node2D
## What a dash can leave behind: it stands there and copies your attacks for a while, a moment
## later and with less power. It aims at the same spot as you did. The moment of its form is when it fades.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const COLOR := Color(0.55, 0.75, 1.6, 0.6)
const FADE_SECONDS := 0.4
const GHOSTS := "ghosts"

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
	add_to_group(GHOSTS)
	add_to_group("shots")  # cleared along with them


func copy(dish: String, goal: Vector2) -> void:
	_waiting.append({"dish": dish, "goal": goal, "wait": float(Data.twists.forms.ghost.delay)})


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
		_attacks.flavors.ghost_faded(self)
		return
	_sprite.modulate.a = COLOR.a * minf(_left / FADE_SECONDS, 1.0)
	for attack in _waiting:
		attack.wait -= delta
	while not _waiting.is_empty() and _waiting[0].wait <= 0.0:
		var attack: Dictionary = _waiting.pop_front()
		var aim := global_position.direction_to(attack.goal)
		_sprite.frame = Fighter.direction_frame(aim)
		_attacks.use(attack.dish, self, aim, attack.goal, Data.twists.forms.ghost.damage)
