extends "res://scripts/game/enemy.gd"
## What the minibosses share: too big to push, scare, slide or get tipsy, and angrier once half
## their health is gone. Honey only holds them briefly. Each has its own script with its own
## mechanic, and drops an ingredient found nowhere else.

const STUCK_SHARE := 0.3
const ANGRY_COLOR := Color(1.25, 0.8, 0.8)

var angry := false


func _physics_process(delta: float) -> void:
	super(delta)
	if not angry and not _is_gone() and vitals.health <= vitals.max_health / 2.0:
		angry = true
		announced.emit("%s is furious!" % _stats.name)


## Too big to freeze, but Chill slows it half as much as others.
func _can_freeze() -> bool:
	return false


func _finish_share() -> float:
	return 0.5


func _pace() -> float:
	return (1.0 + super()) / 2.0


func title() -> String:
	return "%s, %s" % [_stats.name, _stats.title]


func stick(seconds: float) -> void:
	super(seconds * STUCK_SHARE)


func stun(_seconds: float) -> void:
	pass


func lose_sight(_seconds: float) -> void:
	pass


func falls_for_decoys() -> bool:
	return false


func scare(_spot: Vector2, _seconds: float) -> void:
	pass


func slide(_slip: Vector2, _seconds: float, _crash: Callable) -> void:
	pass


func make_tipsy(_seconds: float, _rules: Dictionary, _bumped: Callable) -> void:
	pass


func take_hit(hit: Hit) -> float:
	if state == State.DIZZY and hit.damage > 0.0:
		hit = hit.stronger(_stats.dizzy_damage_taken)
	var done := super(hit)
	_push_left = 0.0
	return done


func _update_vitals(delta: float) -> void:
	super(delta)
	if angry and _flash <= 0.0:
		sprite.modulate *= ANGRY_COLOR
	sprite.rotation = 0.12 * sin(_state_left * 9.0) if state == State.DIZZY else 0.0


func _has_bar() -> bool:
	return false


func debug_text() -> String:
	return super() + ("\nDizzy: takes extra damage" if state == State.DIZZY else "")
