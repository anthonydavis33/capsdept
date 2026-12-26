extends "res://scripts/game/usable.gd"
## Holds one secondary weapon in the kitchen. Ones you haven't brought back yet are a dark shape.

const LOCKED := Color(0.0, 0.0, 0.0, 0.55)
const TAKEN := Color(1.0, 1.0, 1.0, 0.2)

@export var weapon := "big_ladle"


func _ready() -> void:
	$Weapon.texture = Data.weapon_art(weapon)


func _refresh() -> void:
	$Weapon.modulate = LOCKED if weapon not in run.unlocked else TAKEN if run.secondary == weapon else Color.WHITE


func prompt() -> String:
	if weapon not in run.unlocked:
		return "??? - find it in the dungeon and get out with it"
	return "" if run.secondary == weapon else "E: take the " + weapon_text(weapon)


func use() -> String:
	return "You took the %s." % Data.weapons[weapon].name if run.choose_secondary(weapon) else ""
