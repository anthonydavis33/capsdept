extends "res://scripts/game/usable.gd"
## A secondary weapon on the dungeon floor. Taking it leaves your old one in its place.

var weapon: String


## Call before setup().
func holding(id: String) -> void:
	weapon = id


func _refresh() -> void:
	$Weapon.texture = Data.weapon_art(weapon)


func prompt() -> String:
	return "E: swap your %s for the %s" % [Data.weapons[run.secondary].name, weapon_text(weapon)]


func use() -> String:
	var taken := weapon
	weapon = run.secondary
	run.hold(taken)  # also redraws this
	return "You took the %s.%s" % [Data.weapons[taken].name, "" if taken in run.unlocked else " Get out with it to keep it."]


func _process(_delta: float) -> void:
	$Weapon.position.y = -4.0 + roundf(2.0 * sin(Time.get_ticks_msec() / 250.0))


func debug_text() -> String:
	return Data.weapons[weapon].name
