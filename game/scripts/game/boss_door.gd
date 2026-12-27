extends "res://scripts/game/usable.gd"
## The big door in the kitchen, with the Critic behind it. Open from the very first run.

signal opened

var _warned := false


func prompt() -> String:
	if not run.planted_boss.is_empty():
		return "E: face the level %d Critic" % run.planted_boss.level
	return "E: face the Critic" + (" again" if run.critic_wins > 0 else "")


## Without a meal it asks twice.
func use() -> String:
	if run.cooking.meal.is_empty() and not _warned:
		_warned = true
		return "\"You haven't cooked anything?\" Press E again to go in hungry."
	opened.emit()
	return ""
