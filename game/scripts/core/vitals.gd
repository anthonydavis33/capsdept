extends RefCounted
## Health, shield, resistances and effects over time for one character.

const Data := preload("res://scripts/core/data.gd")

signal hurt(amount: float)
signal died
signal saved  # by a last chance

var max_health: float
var health: float
var shield := 0.0
var resists := {}  # kind of damage -> percent of it ignored. Below zero it hurts more.
var healing := 1.0  # how much of it works
var last_chance := 0.0  # health to get back up with, once, instead of dying
var protected := false  # nothing hurts, effects over time included
var _over_time: Dictionary[String, Dictionary] = {}  # effect -> {ticks, wait, stacks}


func _init(maximum: float) -> void:
	max_health = maximum
	health = maximum


func is_dead() -> bool:
	return health <= 0.0


## What is left of a hit after armor and resistances, by kind. Shares say how much of it is what.
func after_resists(amount: float, shares: Dictionary) -> Dictionary:
	var left := {}
	for kind: String in shares:
		left[kind] = amount * shares[kind] * (1.0 - clampf(resists.get(kind, 0.0), Data.elements.least, Data.elements.most) / 100.0)
	return left


## Returns the damage done after resistances and Acid, including what the shield took. Arcane goes
## through a shield. Never more than `most`.
func damage(amount: float, shares: Dictionary = {"blunt": 1.0}, most: float = INF) -> float:
	if is_dead() or protected or amount <= 0.0:
		return 0.0
	var left := after_resists(amount, shares)
	amount = 0.0
	for kind: String in left:
		amount += left[kind]
	if amount <= 0.0:
		return 0.0
	var arcane: float = left.get("arcane", 0.0) / amount
	for effect in _over_time:
		amount *= Data.balance.effects[effect].get("damage_taken", 1.0)
	amount = minf(amount, most)
	var absorbed := minf(shield, amount * (1.0 - arcane))
	shield -= absorbed
	health = maxf(health - (amount - absorbed), 0.0)
	hurt.emit(amount)
	if is_dead() and last_chance > 0.0:
		health = minf(last_chance, max_health)
		last_chance = 0.0
		_over_time.clear()
		saved.emit()
	elif is_dead():
		_die()
	return amount


## Whatever its health, shield or protection.
func kill() -> void:
	if not is_dead():
		health = 0.0
		_die()


func _die() -> void:
	_over_time.clear()
	died.emit()


func heal(amount: float) -> void:
	if not is_dead():
		health = minf(health + amount * healing, max_health)


## Extra maximum health comes filled. Losing some only caps the current health.
func set_max_health(maximum: float) -> void:
	if not is_dead():
		health = minf(health + maxf(maximum - max_health, 0.0), maximum)
	max_health = maximum


## Applying an effect again restarts its duration without delaying the next tick.
## Only effects with max_stacks above 1 get stronger.
func apply_effect(effect: String, lasting: float = 1.0) -> void:
	var data: Dictionary = Data.balance.effects[effect]
	if is_dead() or not data.has("ticks"):
		return
	var old: Dictionary = _over_time.get(effect, {"wait": data.interval, "stacks": 0, "ticks": 0})
	_over_time[effect] = {
		"ticks": maxi(roundi(data.ticks * lasting), old.ticks),
		"wait": old.wait,
		"stacks": mini(old.stacks + 1, int(data.max_stacks)),
	}


func end_effect(effect: String) -> void:
	_over_time.erase(effect)


func active_effects() -> Array[String]:
	return _over_time.keys()


func stacks(effect: String) -> int:
	return _over_time[effect].stacks if _over_time.has(effect) else 0


func tick(delta: float) -> void:
	for effect in active_effects():
		if not _over_time.has(effect):
			continue  # an earlier one was deadly, which clears them all
		var data: Dictionary = Data.balance.effects[effect]
		var state := _over_time[effect]
		state.wait -= delta
		while state.wait <= 0.0001 and state.ticks > 0 and not is_dead():
			state.wait += data.interval
			state.ticks -= 1
			damage(data.damage * state.stacks, {data.get("kind", "blunt"): 1.0})
		if state.ticks <= 0:
			_over_time.erase(effect)
