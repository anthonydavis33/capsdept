extends "res://scripts/game/enemy.gd"
## A small cactus in the way. It only stops you: others know how to get through. It dries out
## after a while.

const GROW_SECONDS := 0.25
const DRY_SECONDS := 2.0
const DRY := Color(0.85, 0.75, 0.45)

var _age := 0.0


func _ready() -> void:
	super()
	add_to_group(HEDGE)
	for other in get_tree().get_nodes_in_group(ENEMIES):
		other.add_collision_exception_with(self)


## Quietly, since many can go at once.
func wither() -> void:
	if not vitals.is_dead() and not is_queued_for_deletion():
		left.emit()


func _burst() -> void:
	Feel.peeled(sprite, Color(str(_stats.color)))


## However it's hit, it stays where it grew.
func _make_room() -> void:
	velocity = Vector2.ZERO


func _move() -> String:
	return "sprout" if _age < GROW_SECONDS else super()


func _move_share(move: String) -> float:
	return _age / GROW_SECONDS if move == "sprout" else super(move)


func _update_vitals(delta: float) -> void:
	super(delta)
	_age += delta
	facing = Vector2.DOWN
	if _age > _stats.lives_seconds - DRY_SECONDS and _flash <= 0.0:
		sprite.modulate *= DRY
	if _age >= _stats.lives_seconds:
		wither()
