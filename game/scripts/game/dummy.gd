extends "res://scripts/game/fighter.gd"
## Can't be killed or moved. Adds up the damage from your attacks and their effects,
## and starts over with the first hit after a pause.

var total := 0.0
var _first := 0.0
var _last := -INF
var _clock := 0.0


func _ready() -> void:
	_start(1.0e9)
	vitals.hurt.connect(_on_hurt)


func _physics_process(delta: float) -> void:
	_clock += delta
	_update_vitals(delta)
	vitals.health = vitals.max_health


func _on_hurt(amount: float) -> void:
	if _clock - _last > Data.balance.dummy_reset_seconds:
		total = 0.0
		_first = _clock
	total += amount
	_last = _clock


func debug_text() -> String:
	var lines: Array[String] = ["Practice dummy"]
	if total > 0.0:
		var seconds := maxf(_last - _first, 1.0)
		lines.append("%d damage in %.1f s" % [roundi(total), seconds])
		lines.append("%d per second" % roundi(total / seconds))
	if not vitals.active_effects().is_empty():
		lines.append("On it: " + _effect_names(vitals.active_effects()))
	return "\n".join(lines)
