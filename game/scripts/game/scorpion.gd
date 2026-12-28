extends "res://scripts/game/lunger.gd"
## Its sting hardly hurts at first. Then it runs, and four seconds later the venom hurts a lot.
## Hitting the Scorpion before that cures you, so turn round and fight it.

const VENOM := Color(0.75, 0.25, 0.95, 0.9)
const VENOM_BACK := Color(0.1, 0.0, 0.15, 0.5)
const RING := 24.0

var venom := 0.0  # seconds before it hurts, or 0


func _landed_on(victim: Node2D) -> void:
	if victim.take_hit(Hit.new(_damage)) <= 0.0:
		return  # dashed or blocked
	venom = _stats.venom_seconds
	state = State.CHASE
	announced.emit("Stung! Hit the scorpion before the venom works.")


func _act(to_target: Vector2, delta: float) -> void:
	if venom <= 0.0 or state != State.CHASE:
		super(to_target, delta)
		return
	velocity = _way_from(target.global_position) * _speed()
	_turn_towards(velocity, _stats.turn_speed, delta)


func _physics_process(delta: float) -> void:
	super(delta)
	if venom <= 0.0 or vitals.is_dead() or not is_instance_valid(target):
		return
	venom = maxf(venom - delta, 0.001)
	queue_redraw()
	# Dashing at the last moment only puts it off.
	if venom <= 0.001 and target._safe_left <= 0.0 and target._hurt_safe <= 0.0:
		_end_venom()
		target.take_hit(Hit.new(roundf(_damage * _stats.venom_damage / _stats.stats.attack_damage)).of("poison"))


func _end_venom() -> void:
	venom = 0.0
	_cooldown = _stats.attack_interval
	queue_redraw()


func take_hit(hit: Hit) -> float:
	var done := super(hit)
	if done > 0.0 and venom > 0.0:
		_end_venom()
		Feel.sound("block", 1.7)
		if is_instance_valid(target):
			Feel.found(target, "Cured", Color(0.6, 1.0, 0.6))
	return done


## The one to hit.
func progress() -> float:
	return venom / _stats.venom_seconds if venom > 0.0 else -1.0


func _update_vitals(delta: float) -> void:
	super(delta)
	if venom > 0.0 and _flash <= 0.0:
		sprite.modulate = Color(1.3, 0.8, 1.6)


## Around you, as time runs out.
func _draw() -> void:
	if venom > 0.0 and is_instance_valid(target):
		var middle := to_local(target.global_position)
		draw_arc(middle, RING, 0.0, TAU, 40, VENOM_BACK, 5.0)
		draw_arc(middle, RING, -PI / 2.0, -PI / 2.0 + TAU * venom / _stats.venom_seconds, 40, VENOM, 4.0)
