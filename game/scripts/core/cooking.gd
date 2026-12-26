extends RefCounted
## Stock, station slots and the eaten meal. No UI or scene code in here.
## Every change is a single step, so an item is always in exactly one place.

const Data := preload("res://scripts/core/data.gd")

signal changed
signal eaten

var stock: Dictionary[String, int] = {}
var slotted: Dictionary[String, String] = {}  # slot -> item
var meal: Dictionary[String, String] = {}  # slot -> item, what is active now


func add(item: String, amount: int = 1) -> bool:
	if amount <= 0 or not Data.is_item(item):
		return false
	stock[item] = count(item) + amount
	changed.emit()
	return true


func count(item: String) -> int:
	return stock.get(item, 0)


## Stock to slot. Whatever was in the slot goes back to stock.
func place(item: String, slot: String) -> bool:
	if count(item) < 1 or not Data.fits(item, slot):
		return false
	_take(item)
	if slotted.has(slot):
		_give_back(slotted[slot])
	slotted[slot] = item
	changed.emit()
	return true


## Slot to slot. Swaps if the target is taken, as long as both items fit.
func move(from: String, to: String) -> bool:
	if from == to or not slotted.has(from) or not Data.fits(slotted[from], to):
		return false
	var item := slotted[from]
	if slotted.has(to):
		if not Data.fits(slotted[to], from):
			return false
		slotted[from] = slotted[to]
	else:
		slotted.erase(from)
	slotted[to] = item
	changed.emit()
	return true


## Slot back to stock.
func take_out(slot: String) -> bool:
	if not slotted.has(slot):
		return false
	_give_back(slotted[slot])
	slotted.erase(slot)
	changed.emit()
	return true


## Uses up everything slotted. The new meal replaces the old one.
func eat() -> bool:
	if slotted.is_empty():
		return false
	meal = slotted
	slotted = {}
	eaten.emit()
	changed.emit()
	return true


func meal_bonus(stat: String) -> float:
	return totals(meal).stats.get(stat, 0.0)


func meal_effects() -> Array[String]:
	return totals(meal).grants


## Adds up a set of slotted items. An effect is on or off, so repeats add nothing.
static func totals(contents: Dictionary[String, String]) -> Dictionary:
	var stats := {}
	var grants: Array[String] = []
	for slot in contents:
		var effect := Data.effect_in(contents[slot], slot)
		for stat: String in effect.stats:
			stats[stat] = stats.get(stat, 0.0) + effect.stats[stat]
		for grant: String in effect.grants:
			if grant not in grants:
				grants.append(grant)
	return {"stats": stats, "grants": grants}


static func describe(contents: Dictionary[String, String]) -> String:
	var sum := totals(contents)
	var parts: Array[String] = []
	for stat: String in sum.stats:
		parts.append("%+d %s" % [int(sum.stats[stat]), Data.balance.stat_names[stat]])
	for grant: String in sum.grants:
		parts.append(Data.balance.effects[grant].hint)
	return "No effect yet" if parts.is_empty() else ", ".join(parts)


## What the item in one slot adds, given the slots before it.
func slot_hint(slot: String) -> String:
	var before: Dictionary[String, String] = {}
	for other in Data.slots:
		if other == slot:
			break
		if slotted.has(other):
			before[other] = slotted[other]
	var effect := Data.effect_in(slotted[slot], slot)
	if effect.stats.is_empty() and not effect.grants.is_empty():
		var already: Array[String] = totals(before).grants
		if effect.grants.all(func(grant: String) -> bool: return grant in already):
			return "Adds nothing"
	return describe({slot: slotted[slot]} as Dictionary[String, String])


func _take(item: String) -> void:
	stock[item] -= 1
	if stock[item] == 0:
		stock.erase(item)


func _give_back(item: String) -> void:
	stock[item] = count(item) + 1
