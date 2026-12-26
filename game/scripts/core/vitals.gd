extends RefCounted
## Health and effects over time for one character.

const Data := preload("res://scripts/core/data.gd")

signal hurt
signal died

var max_health: float
var health: float
var _over_time: Dictionary[String, Dictionary] = {}  # effect -> {ticks, wait}


func _init(maximum: float) -> void:
	max_health = maximum
	health = maximum


func is_dead() -> bool:
	return health <= 0.0


func damage(amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	hurt.emit()
	if is_dead():
		_over_time.clear()
		died.emit()


func set_max_health(maximum: float) -> void:
	max_health = maximum
	health = minf(health, maximum)


## Applying an effect again restarts its duration. It doesn't stack or delay the next tick.
func apply_effect(effect: String) -> void:
	if is_dead():
		return
	var data: Dictionary = Data.balance.effects[effect]
	var wait: float = _over_time[effect].wait if _over_time.has(effect) else float(data.interval)
	_over_time[effect] = {"ticks": int(data.ticks), "wait": wait}


func active_effects() -> Array[String]:
	return _over_time.keys()


func tick(delta: float) -> void:
	for effect in active_effects():
		var data: Dictionary = Data.balance.effects[effect]
		var state := _over_time[effect]
		state.wait -= delta
		while state.wait <= 0.0001 and state.ticks > 0 and not is_dead():
			state.wait += data.interval
			state.ticks -= 1
			damage(data.damage)
		if state.ticks <= 0:
			_over_time.erase(effect)
