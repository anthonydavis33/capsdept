extends "res://scripts/game/usable.gd"
## The big door in the kitchen. Nothing opens it yet.


func prompt() -> String:
	return "E: try the big door"


func use() -> String:
	return "Locked tight. Something huge is moving behind it."
