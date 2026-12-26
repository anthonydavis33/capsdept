extends "res://scripts/game/usable.gd"
## The hearth. Walk up to it and press E to open the cooking screen.

signal opened


func prompt() -> String:
	return "E: cook"


func use() -> String:
	opened.emit()
	return ""


func debug_text() -> String:
	return "Cooking station"
