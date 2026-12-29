extends RefCounted
## One hit on its way to a character.

var damage := 0.0
var effects: Array[String] = []
var lasting := 1.0  # how long the effects last, where 1 is normal
var from := Vector2.INF  # where it came from, or INF if it can't be blocked from any side
var push := Vector2.ZERO  # pixels
var weight := 0.0  # how heavy it feels, 0 to 1. A heavy push also stops whoever it hits.
var plain := false  # sets off no forms, because they only work now and then
var kind := ""  # from elements.json, or "" for what the place and the Spore make of it
var lingers := false  # from the floor or another hit: no evading it, and it sets off nothing more
var through := 0.0  # how much of it a guard or shell doesn't stop, 0 to 1
var crit := false  # shown bigger and in yellow, also for other extra damage


func _init(amount: float = 0.0, what: Array[String] = [], effect_length: float = 1.0) -> void:
	damage = amount
	effects = what
	lasting = effect_length


## Says what kind of damage it is. Returns itself.
func of(what: String, from_the_floor: bool = false) -> RefCounted:
	kind = what
	lingers = from_the_floor
	return self


## A copy with more or less damage. Others may still be hit by the same one.
func times(amount: float) -> RefCounted:
	var copy: RefCounted = get_script().new(damage * amount, effects, lasting)
	copy.from = from
	copy.push = push
	copy.weight = weight
	copy.crit = crit
	copy.plain = plain
	copy.kind = kind
	copy.through = through
	copy.lingers = lingers
	return copy


## For a victim that is open to it. Shown like a crit.
func stronger(amount: float) -> RefCounted:
	var copy := times(amount)
	copy.crit = true
	return copy


## A copy that only pushes, for a victim that blocked it.
func blocked() -> RefCounted:
	var copy: RefCounted = get_script().new()
	copy.from = from
	copy.push = push
	copy.weight = weight
	return copy
