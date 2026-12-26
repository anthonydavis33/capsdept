extends RefCounted
## Everything that must outlive a room: stock, slots, meal, discoveries, run bag, potions,
## player stats, the chosen chef and their weapons.
## main.gd owns it and hands it to each room.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

signal loadout_changed

var cooking := Cooking.new()
var in_dungeon := false
var bag: Dictionary[String, int] = {}  # found this run, not safe yet
var potions := 0
var potion_left := 0.0  # seconds the last potion's effects still last
var chef: String = Data.balance.starting_chef
var secondary: String  # the one in hand
var home_secondary: String  # chosen in the kitchen, and safe
var unlocked: Array[String] = []  # secondaries
var critic_wins := 0  # how often the first boss was beaten


func _init() -> void:
	unlocked.assign(Data.balance.starting_secondaries)
	home_secondary = unlocked[0]
	secondary = home_secondary
	var start: Dictionary = Data.balance.starting_stock
	for id in Data.pantry():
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


## Takes this one out of the bag.
func take(item: String) -> bool:
	if bag.get(item, 0) < 1:
		return false
	bag[item] -= 1
	if bag[item] == 0:
		bag.erase(item)
	return true


## Takes one random ingredient out of the bag. Returns "" if there is none.
func lose_one(rng: RandomNumberGenerator) -> String:
	if bag.is_empty():
		return ""
	var at := rng.randi() % bag_size()
	for item in bag:
		at -= bag[item]
		if at < 0:
			take(item)
			return item
	return ""


func bag_size() -> int:
	var size := 0
	for item in bag:
		size += bag[item]
	return size


func choose_chef(id: String) -> void:
	chef = id
	loadout_changed.emit()


## In the kitchen, from the ones you own.
func choose_secondary(id: String) -> bool:
	if id not in unlocked:
		return false
	home_secondary = id
	hold(id)
	return true


## Found in the dungeon, or tried in practice. It's only yours once you extract with it.
func hold(id: String) -> void:
	secondary = id
	loadout_changed.emit()


func weapon_id(dish: String) -> String:
	return secondary if dish == "appetizer" else str(Data.chefs[chef].primary)


## Main Dish goes with the primary weapon, and Appetizer with the secondary.
func weapon(dish: String) -> Dictionary:
	return Data.weapons[weapon_id(dish)]


func weapon_damage(dish: String) -> float:
	return stat("secondary_damage" if dish == "appetizer" else "attack_damage") * weapon(dish).damage


## Skips whatever no longer exists.
func restore_loadout(new_chef: String, new_secondary: String, new_unlocked: Array) -> void:
	if Data.chefs.has(new_chef):
		chef = new_chef
	for id: String in new_unlocked:
		if Data.is_secondary(id) and id not in unlocked:
			unlocked.append(id)
	if not choose_secondary(new_secondary):
		loadout_changed.emit()


## Keeps the whole bag, and unlocks the secondary in hand. Returns how many ingredients that was.
func extract() -> int:
	if secondary not in unlocked:
		unlocked.append(secondary)
	choose_secondary(secondary)
	return _finish(bag_size(), null)


## Keeps a random half of the bag, counted item by item and rounded up. Stock is safe.
## A secondary found on the way is lost.
func die(rng: RandomNumberGenerator) -> int:
	hold(home_secondary)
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


func twist(dish: String, id: String) -> float:
	return cooking.twist(dish, id)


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
