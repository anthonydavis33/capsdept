extends Node2D
## Something you can walk up to and use with E. The room finds the nearest one.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")

@export var reach := 36.0  # pixels

@export var opens_with := ""  # not there before this is open, see RunState.is_open

var run: RunState
var lift := 0.0  # how much higher the prompt has to be than usual


## The room calls this for everything painted into its scene.
func setup(state: RunState) -> void:
	run = state
	if not run.is_open(opens_with):
		queue_free()
		return
	run.loadout_changed.connect(_refresh)
	_refresh()


## Redraws after the chef or a weapon changes.
func _refresh() -> void:
	pass


## What E does here, or "" if there's nothing to use right now.
func prompt() -> String:
	return ""


## Returns a message to show.
func use() -> String:
	return ""


static func weapon_text(id: String) -> String:
	return "%s (%s)" % [Data.weapons[id].name, Data.weapons[id].about]
