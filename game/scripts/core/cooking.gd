extends RefCounted
## Stock, station slots and the eaten meal. No UI or scene code in here.
## Every change is a single step, so an item is always in exactly one place.

const Data := preload("res://scripts/core/data.gd")
const Recipe := preload("res://scripts/core/recipe.gd")

signal changed
signal eaten

var stock: Dictionary[String, int] = {}
var slotted: Dictionary[String, String] = {}  # slot -> item
var meal: Dictionary[String, String] = {}  # slot -> item, what is active now
var known: Dictionary[String, bool] = {}  # "pepper/main_dish", once eaten there
var known_reactions: Dictionary[String, bool] = {}
var new_reactions: Array[String] = []  # first seen in the current meal
var _active := {}  # Recipe.totals of the meal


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
	_active = Recipe.totals(meal, Data.reactions.keys())
	for slot in meal:
		known[_known_key(meal[slot], slot)] = true
	new_reactions.clear()
	for dish: String in _active:
		for reaction: String in _active[dish].reactions:
			if not known_reactions.has(reaction):
				known_reactions[reaction] = true
				new_reactions.append(reaction)
	eaten.emit()
	changed.emit()
	return true


## When a run ends.
func clear_meal() -> void:
	meal = {}
	_active = {}
	new_reactions.clear()
	eaten.emit()
	changed.emit()


## Replaces everything with what a save holds, leaving out anything that no longer exists.
func restore(new_stock: Dictionary, new_meal: Dictionary, new_known: Array, new_reactions_known: Array) -> void:
	stock.clear()
	slotted.clear()
	meal.clear()
	known.clear()
	known_reactions.clear()
	new_reactions.clear()
	for item: String in new_stock:
		if Data.is_item(item) and int(new_stock[item]) > 0:
			stock[item] = int(new_stock[item])
	for slot: String in new_meal:
		if Data.fits(new_meal[slot], slot):
			meal[slot] = new_meal[slot]
	for entry: String in new_known:
		known[entry] = true
	for reaction: String in new_reactions_known:
		if Data.reactions.has(reaction):
			known_reactions[reaction] = true
	_active = Recipe.totals(meal, Data.reactions.keys())
	eaten.emit()
	changed.emit()


func bonus(stat: String) -> float:
	var sum := 0.0
	for dish: String in _active:
		sum += _active[dish].stats.get(stat, 0.0)
	return sum


## Effects the meal gives one dish's action.
func effects(dish: String) -> Array[String]:
	var granted: Array[String] = []
	if _active.has(dish):
		granted.assign(_active[dish].grants)
	return granted


## How long that dish's effects last, where 1 is normal.
func lasting(dish: String) -> float:
	return _active[dish].lasting if _active.has(dish) else 1.0


## One line per dish of the eaten meal.
func meal_lines() -> Array[String]:
	var lines: Array[String] = []
	for dish: String in _active:
		lines.append("%s: %s" % [Data.dish_name(dish), Recipe.describe(dish, _active[dish])])
	return lines


## One line per dish of what is slotted, showing only what the player has discovered.
func preview_lines() -> Array[String]:
	var seen: Dictionary[String, String] = {}
	var hidden: Array[String] = []
	for slot in slotted:
		if known.has(_known_key(slotted[slot], slot)):
			seen[slot] = slotted[slot]
		elif Data.dish_of(slot) not in hidden:
			hidden.append(Data.dish_of(slot))
	var sums := Recipe.totals(seen, known_reactions.keys())
	var lines: Array[String] = []
	for dish: Dictionary in Data.dishes:
		var parts: Array[String] = []
		if sums.has(dish.id):
			parts.append(Recipe.describe(dish.id, sums[dish.id]))
		if dish.id in hidden:
			parts.append("???")
		if not parts.is_empty():
			lines.append("%s: %s" % [dish.name, ", ".join(parts)])
	return lines


## Everything in stock that fits a slot: by ingredient in data order, best quality first.
func choices(slot: String) -> Array[String]:
	var items: Array[String] = []
	for id: String in Data.ingredients:
		for quality: int in [3, 2, 1]:
			var item := Data.make_item(id, quality)
			if count(item) > 0 and Data.fits(item, slot):
				items.append(item)
	return items


## Discovered reactions that putting this item in the slot would set off.
## Undiscovered items don't count, just like in the preview.
func new_reactions_with(item: String, slot: String) -> Array[String]:
	var found: Array[String] = []
	if not known.has(_known_key(item, slot)):
		return found
	var others: Array[String] = []
	for other in slotted:
		if other != slot and Data.dish_of(other) == Data.dish_of(slot) and known.has(_known_key(slotted[other], other)):
			others.append(slotted[other])
	var together := others.duplicate()
	together.append(item)
	for id: String in known_reactions:
		if Recipe.reacts(id, Data.dish_of(slot), together) and not Recipe.reacts(id, Data.dish_of(slot), others):
			found.append(id)
	return found


func slot_hint(slot: String) -> String:
	return hint(slotted[slot], slot)


## What an item does or would do in a slot, or ??? until it has been eaten in that dish.
func hint(item: String, slot: String) -> String:
	if not known.has(_known_key(item, slot)):
		return "???"
	var dish := Data.dish_of(slot)
	var effect := Data.effect_in(item, dish)
	if effect.stats.is_empty() and effect.amplify == 0.0 and not effect.grants.is_empty():
		var already: Array = []
		for other in Data.slots:
			if other == slot:
				if slotted.get(slot, "") == item:
					break  # of two that do the same, the first one counts
				continue
			if slotted.has(other) and Data.dish_of(other) == dish:
				already.append_array(Data.effect_in(slotted[other], dish).grants)
		if effect.grants.all(func(grant: String) -> bool: return grant in already):
			return "Adds nothing"
	return Recipe.describe_item(item, dish)


func _known_key(item: String, slot: String) -> String:
	return "%s/%s" % [item.get_slice(":", 0), Data.dish_of(slot)]


func _take(item: String) -> void:
	stock[item] -= 1
	if stock[item] == 0:
		stock.erase(item)


func _give_back(item: String) -> void:
	stock[item] = count(item) + 1
