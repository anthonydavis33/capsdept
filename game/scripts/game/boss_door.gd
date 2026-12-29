extends "res://scripts/game/usable.gd"
## The big door in the kitchen, with the Critic behind it. Locked for the first few runs of a new game.

signal opened

var _warned := false


func prompt() -> String:
	if not run.is_open("boss_door"):
		return "E: knock on the big door"
	if not run.planted_boss.is_empty():
		return "E: face the level %d Critic" % run.planted_boss.level
	if not run.cooking.taken.is_empty():
		return "E: face the Host, who has your %s" % run.cooking.taken.name
	return "E: face the Critic" + (" again" if run.critic_wins > 0 else "")


## Without a meal it asks twice.
func use() -> String:
	if not run.is_open("boss_door"):
		return "\"We're not ready to order.\" It's locked from the inside."
	if run.cooking.meal.is_empty() and not _warned:
		_warned = true
		return "\"You haven't cooked anything?\" Press {interact} again to go in hungry."
	opened.emit()
	return ""
