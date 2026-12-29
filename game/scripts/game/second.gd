extends "res://scripts/game/ghost.gd"
## The second you of a Sunday Roast. It walks where you just walked, and copies your attacks for as
## long as the meal has it.

const SECONDS_OF_YOU := "second_yous"
const WARM := Color(1.5, 1.1, 0.75, 0.75)
const DRIFT := 14.0  # how fast it catches up

var _you: Fighter
var _way := PackedVector2Array()  # where you were, a spot per frame
var _behind: int
var _beside: float


func follow(attacks: Node, player: Fighter, rules: Dictionary) -> void:
	setup(attacks, player, INF)
	_you = player
	power = rules.power
	_behind = int(rules.behind * Engine.physics_ticks_per_second)
	_beside = Data.pixels(rules.beside)
	is_echo = true  # it never fades, so it has no moment either
	_sprite.modulate = WARM
	position = player.global_position + Vector2(-_beside, 0)


func _ready() -> void:
	super()
	add_to_group(SECONDS_OF_YOU)


func _physics_process(delta: float) -> void:
	_way.append(_you.global_position)
	if _way.size() > _behind:
		_way.remove_at(0)
	# Never right on top of you.
	var goal := _way[0]
	if goal.distance_to(_you.global_position) < _beside:
		var way := _you.global_position.direction_to(position)
		goal = _you.global_position + (way if way != Vector2.ZERO else Vector2.LEFT) * _beside
	position = position.lerp(goal, minf(DRIFT * delta, 1.0))
	if _waiting.is_empty():
		_sprite.frame = _you.sprite.frame
	_do_waiting(delta)
