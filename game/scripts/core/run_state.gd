extends RefCounted
## Everything that must outlive a room: stock, slots, meal, discoveries, run bag, potions,
## player stats, the chosen chef and their weapons.
## main.gd owns it and hands it to each room.

const Data := preload("res://scripts/core/data.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

const ALL_OPEN := 99

signal loadout_changed
signal page_read(id: String)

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
var spores: Array[Dictionary] = []  # see spore.gd
var spore_bag: Array[Dictionary] = []  # found this run, not safe yet
var planted := {}  # what the next dungeon grows from, or {}
var planted_boss := {}  # what changes the Critic next time, or {}
var boss_level := 0  # the highest boss Spore he was beaten with
var second_wind_used := false
var has_walked := false  # the first thing the first night teaches, once per visit
var nights := ALL_OPEN  # runs behind you, which open the kitchen up at the start of a game
var fed: Array[String] = []  # ingredients given along with it
var favor := {}  # what someone in the kitchen wants for a rumor: {"guest", "ingredient"}, or {}
var rumor := false  # someone saw a page behind the left door, so there will be one


func _init() -> void:
	unlocked.assign(Data.balance.starting_secondaries)
	home_secondary = unlocked[0]
	secondary = home_secondary
	_fill_pantry()
	cooking.eaten.connect(refill_potions)


## A new game: nothing in the pantry, and hardly anything open.
func begin() -> void:
	nights = 0
	cooking.stock.clear()


## Has played before. Everything is open, with a little in the pantry.
func skip_opening() -> void:
	nights = ALL_OPEN
	_fill_pantry()


## Whether something in the kitchen is there yet. See opening.json.
func is_open(what: String) -> bool:
	return what == "" or nights >= int(Data.opening.open_after[what])


## Returns what that opened.
func end_night() -> Array[String]:
	var before: Array = Data.opening.open_after.keys().filter(is_open)
	nights = mini(nights + 1, ALL_OPEN)
	if nights == 1:
		for item: String in Data.opening.shelf:
			cooking.add(item)
	var opened: Array[String] = []
	opened.assign(Data.opening.open_after.keys().filter(func(what: String) -> bool: return is_open(what) and what not in before))
	return opened


## Yours at once, even if you don't make it home.
func read_page(id: String) -> void:
	cooking.read_page(id)
	page_read.emit(id)


## The recipe whose page is in the next dungeon, or "". You never know, unless someone saw it.
func hidden_page(rng: RandomNumberGenerator) -> String:
	var left := cooking.untold()
	if left.is_empty() or not is_open("guests"):
		return ""
	var percent: float = Data.balance.pages.percent + Data.balance.pages.percent_per_level * int(planted.get("level", 0))
	return left[rng.randi() % left.size()] if rumor or rng.randf() * 100.0 < percent else ""


## After a run, one of the guests may want something that only enemies drop.
func ask_favor(rng: RandomNumberGenerator) -> void:
	if not favor.is_empty() or not is_open("guests") or rumor or cooking.untold().is_empty():
		return
	var wanted: Array[String] = favor_ingredients()
	var guests: Array = Data.balance.pages.guests
	favor = {"guest": guests[rng.randi() % guests.size()], "ingredient": wanted[rng.randi() % wanted.size()]}


static func favor_ingredients() -> Array[String]:
	var ids: Array[String] = []
	for biome: Dictionary in Data.biomes.values():
		for kind: String in biome.enemies:
			var id: String = Data.balance.enemies[kind].ingredient
			if Data.ingredients[id].get("found_only", false) and id not in ids:
				ids.append(id)
	return ids


## Whether this guest is waiting for something.
func wants(guest: String) -> bool:
	return favor.get("guest", "") == guest and not cooking.untold().is_empty()


func favor_count() -> int:
	var amount := 0
	for quality: int in [1, 2, 3]:
		amount += cooking.count(Data.make_item(favor.ingredient, quality))
	return amount


## Hands over the plainest ones you have. They tell you about a page for it. Returns whether you had enough.
func do_favor() -> bool:
	if favor_count() < int(Data.balance.pages.favor_count):
		return false
	var left := int(Data.balance.pages.favor_count)
	for quality: int in [1, 2, 3]:
		while left > 0 and cooking.remove(Data.make_item(favor.ingredient, quality)):
			left -= 1
	favor = {}
	rumor = true
	return true


func _fill_pantry() -> void:
	var start_with: Dictionary = Data.balance.starting_stock
	for id in Data.pantry():
		cooking.add(Data.make_item(id, int(start_with.quality)), int(start_with.count))


func start() -> void:
	in_dungeon = true
	bag.clear()
	spore_bag.clear()
	refill_potions()


## Picked-up ingredients are only safe once you extract.
func collect(item: String, count: int) -> void:
	if in_dungeon:
		bag[item] = bag.get(item, 0) + count
	else:
		cooking.add(item, count)


## The Mycelium wakes when the Critic is beaten. Having a Spore is enough too, for practice.
func is_mycelium_awake() -> bool:
	return critic_wins > 0 or not spores.is_empty() or not planted.is_empty() or not planted_boss.is_empty()


## No Spore above this is found yet. Levels 6 and up need a win against the Critic with a level 5 one.
func deepest() -> int:
	return int(Data.spores.highest if boss_level >= int(Data.spores.open_until) else Data.spores.open_until)


func collect_spore(spore: Dictionary) -> void:
	(spore_bag if in_dungeon else spores).append(spore)


## Swaps with the one planted before. Boss Spores have their own place.
func plant(index: int) -> void:
	var spore: Dictionary = spores.pop_at(index)
	if Spore.is_boss(spore):
		dig_up_boss()
		planted_boss = spore
		return
	if not planted.is_empty():
		spores.append(planted)
	planted = spore


func dig_up_boss() -> void:
	if not planted_boss.is_empty():
		spores.append(planted_boss)
	planted_boss = {}


## Gives back what was fed to it too.
func dig_up() -> void:
	if not planted.is_empty():
		spores.append(planted)
	planted = {}
	while not fed.is_empty():
		cooking.add(fed.pop_back())


## From stock. Rare ingredients come from no biome, so they can't pull it anywhere.
func feed(item: String) -> bool:
	if planted.is_empty() or fed.size() >= int(Data.spores.most_fed) or Data.biome_of(item) == "" or not cooking.remove(item):
		return false
	fed.append(item)
	return true


func take_back(index: int) -> void:
	cooking.add(fed.pop_at(index))


## Gone, win or lose.
func use_spore() -> void:
	planted = {}
	fed.clear()


## The one for the Critic is gone too, once you go in.
func use_boss_spore() -> Dictionary:
	var spore := planted_boss
	planted_boss = {}
	return spore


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
	spores.append_array(spore_bag)
	spore_bag.clear()
	return _finish(bag_size(), null)


## Keeps a random half of the bag, counted item by item and rounded up. The same goes for Spores.
## Stock is safe.
## A secondary found on the way is lost.
func die(rng: RandomNumberGenerator) -> int:
	hold(home_secondary)
	for i in ceili(spore_bag.size() / 2.0):
		spores.append(spore_bag.pop_at(rng.randi() % spore_bag.size()))
	spore_bag.clear()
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
	var value: float = Data.balance.player.stats[stat_name] + cooking.bonus(stat_name)
	return maxf(value, Data.balance.player.least_health) if stat_name == "max_health" else value


func twist(dish: String, id: String) -> float:
	return cooking.twist(dish, id)


func refill_potions() -> void:
	potions = int(stat("potion_charges"))
	potion_left = 0.0
	second_wind_used = false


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
