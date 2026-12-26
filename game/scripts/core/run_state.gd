extends RefCounted
## Everything that must outlive a room: stock, slots, meal, discoveries, run bag, potions and
## player stats.
## main.gd owns it and hands it to each room.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

var cooking := Cooking.new()
var in_dungeon := false
var bag: Dictionary[String, int] = {}  # found this run, not safe yet
var potions := 0
var potion_left := 0.0  # seconds the last potion's effects still last


func _init() -> void:
	var start: Dictionary = Data.balance.starting_stock
	for id: String in Data.ingredients:
		cooking.add(Data.make_item(id, int(start.quality)), int(start.count))
	cooking.eaten.connect(refill_potions)


func start() -> void:
	in_dungeon = true
	bag.clear()
	refill_potions()


## Picked-up ingredients are only safe once you extract.
func collect(item: String, count: int) -> void:
	if in_dungeon:
		bag[item] = bag.get(item, 0) + count
	else:
		cooking.add(item, count)


func bag_size() -> int:
	var size := 0
	for item in bag:
		size += bag[item]
	return size


## Keeps the whole bag. Returns how many that was.
func extract() -> int:
	return _finish(bag_size(), null)


## Keeps a random half of the bag, counted item by item and rounded up. Stock is safe.
func die(rng: RandomNumberGenerator) -> int:
	return _finish(ceili(bag_size() / 2.0), rng)


func _finish(keep: int, rng: RandomNumberGenerator) -> int:
	var items: Array[String] = []
	for item in bag:
		for i in bag[item]:
			items.append(item)
	for i in keep:
		cooking.add(items.pop_at(rng.randi() % items.size() if rng != null else 0))
	bag.clear()
	in_dungeon = false
	cooking.clear_meal()
	return keep


## A player stat with the current meal applied.
func stat(stat_name: String) -> float:
	return Data.balance.player.stats[stat_name] + cooking.bonus(stat_name)


func refill_potions() -> void:
	potions = int(stat("potion_charges"))
	potion_left = 0.0


func use_potion() -> bool:
	if potions < 1:
		return false
	potions -= 1
	if not cooking.effects("drink").is_empty():
		potion_left = Data.balance.player.potion_seconds * cooking.lasting("drink")
	return true


func tick(delta: float) -> void:
	potion_left = maxf(potion_left - delta, 0.0)


## Effects on hits from one dish's action. A potion adds its own to every attack while it lasts.
func attack_effects(dish: String) -> Array[String]:
	var effects := cooking.effects(dish)
	if potion_left > 0.0:
		for effect in cooking.effects("drink"):
			if effect not in effects:
				effects.append(effect)
	return effects
