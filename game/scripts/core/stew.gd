extends RefCounted
## What is in the stockpot of one safe room. Ingredients come from the run bag. Eaten right away they
## only heal. Each room cleared while they simmer makes them better, and then they also join the
## Main Dish for the rest of the run.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")

var parts: Array[Dictionary] = []  # {"item", "rooms": cleared since it went in}


func add(run: RunState, item: String) -> bool:
	if parts.size() >= int(Data.balance.stew.most) or not run.take(item):
		return false
	parts.append({"item": item, "rooms": 0})
	return true


func take_out(run: RunState, index: int) -> void:
	run.collect(parts.pop_at(index).item, 1)


func simmer() -> void:
	for part in parts:
		part.rooms += 1


func healing() -> float:
	var sum := 0.0
	for part in parts:
		sum += Data.balance.stew.heal + Data.balance.stew.heal_per_quality * Data.quality_of(part.item) + Data.balance.stew.heal_per_room * part.rooms
	return sum


## What a part adds to the Main Dish, or "" if it hasn't simmered yet. Better quality has a head start.
static func ready_item(part: Dictionary) -> String:
	if part.rooms <= 0:
		return ""
	var progress: int = part.rooms + Data.quality_of(part.item) - 1
	var quality := clampi(ceili(progress / float(Data.balance.stew.rooms_per_quality)), 1, 3)
	return Data.make_item(part.item.get_slice(":", 0), quality, Data.trait_of(part.item) if quality == 3 else "")


## Empties the pot. Returns how much it heals, and adds what has simmered to the meal.
func eat(run: RunState) -> float:
	var heals := healing()
	var ready: Array[String] = []
	for part in parts:
		if ready_item(part) != "":
			ready.append(ready_item(part))
		if Data.trait_of(part.item) == "leftover":
			run.collect(Data.make_item(part.item.get_slice(":", 0), 3), 1)
	parts.clear()
	if not ready.is_empty():
		run.cooking.add_extras(ready)
	return heals
