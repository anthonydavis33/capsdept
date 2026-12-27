extends RefCounted
## Tests cook a lot, so they start with more than a new player does.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")


static func fill(run: RunState) -> RunState:
	run.cooking.stock.clear()
	for id in Data.pantry():
		run.cooking.add(Data.make_item(id, 2), 4)
	return run
