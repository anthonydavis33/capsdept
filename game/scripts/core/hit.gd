extends RefCounted
## One hit on its way to a character.

var damage := 0.0
var effects: Array[String] = []
var lasting := 1.0  # how long the effects last, where 1 is normal
var from := Vector2.INF  # where it came from, or INF if it can't be blocked from any side
var push := Vector2.ZERO  # pixels
var weight := 0.0  # how heavy it feels, 0 to 1. A heavy push also stops whoever it hits.
var crit := false  # shown bigger and in yellow, also for other extra damage


func _init(amount: float = 0.0, what: Array[String] = [], effect_length: float = 1.0) -> void:
	damage = amount
	effects = what
	lasting = effect_length


## A copy that does more damage, for a victim that is open to it. Others may be hit by the same one.
func stronger(times: float) -> RefCounted:
	var copy: RefCounted = get_script().new(damage * times, effects, lasting)
	copy.from = from
	copy.push = push
	copy.weight = weight
	copy.crit = true
	return copy


## A copy that only pushes, for a victim that blocked it.
func blocked() -> RefCounted:
	var copy: RefCounted = get_script().new()
	copy.from = from
	copy.push = push
	copy.weight = weight
	return copy
