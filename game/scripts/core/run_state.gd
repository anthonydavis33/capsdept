extends RefCounted
## Everything that must outlive a room: stock, slots, meal, discoveries, run bag, potions,
## player stats, the chosen chef and their weapons.
## main.gd owns it and hands it to each room.

const Data := preload("res://scripts/core/data.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const Web := preload("res://scripts/core/web.gd")
const Loot := preload("res://scripts/core/loot.gd")

const ALL_OPEN := 99

signal loadout_changed
signal page_read(id: String)
signal trait_found(id: String)  # for the first time
signal part_found(part: String, is_new: bool)
signal grown  # the path of this chef changed

var cooking := Cooking.new()
var in_dungeon := false
var bag: Dictionary[String, int] = {}  # found this run, not safe yet
var potions := 0
var potion_left := 0.0  # seconds the last potion's effects still last
var chef: String = Data.balance.starting_chef
var secondary: String  # the one in hand
var home_secondary: String  # chosen in the kitchen, and safe
var unlocked: Array[String] = []  # secondaries
var critic_wins := 0:  # how often the first boss was beaten
	set(times):
		critic_wins = times
		cooking.pressed = times > 0
var host_wins := 0  # how often you won a page back
var longest_table := 0  # courses, in one night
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
var deeds := 0  # what cleared rooms and beaten bosses are worth for the web of passives
var paths: Dictionary[String, Array] = {}  # chef -> passives, see web.gd
var traits_found: Array[String] = []
var parts: Array[String] = []  # of primary weapons, like "head/wok", see Data.part_about
var iron := 0  # from those you already had
var builds: Dictionary[String, Dictionary] = {}  # chef -> {"head", "handle", "temper"}, without what they start with
var dungeon := {}  # the rules of the room you're in, see spore.gd
var rumor := false  # someone saw a page behind the left door, so there will be one
var rooted := 1.0  # how much further your weapons reach while Tomato Salad has you planted
var _made: Dictionary[String, Dictionary] = {}  # weapons put together, by "head/handle"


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
	if what.begins_with("bench/"):
		return what.get_slice("/", 1) in cooking.benches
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
	var left := cooking.untold(planted.get("mods", []))
	var pressed := left.filter(func(id: String) -> bool: return not Data.mix_trait(id).is_empty())
	if not pressed.is_empty() and rng.randf() * 100.0 < Data.balance.pages.pressed_percent:
		left.assign(pressed)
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


## What you've done and found out, all together. Every so much of it is another passive.
func growth() -> int:
	return deeds + cooking.worth()


func passive_points() -> int:
	return Web.points(growth())


func path() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(paths.get(chef, []))
	return ids


func points_left() -> int:
	return passive_points() - path().size()


func has_passive(id: String) -> bool:
	return id in paths.get(chef, [])


## Why this one can't be learned now, or "".
func learn_problem(id: String) -> String:
	if not Web.is_next(path(), chef, id):
		return "Too far away. Grow towards it first."
	return "" if points_left() > 0 else "You have no points left."


## Why it can't be given back, or "".
func forget_problem(id: String) -> String:
	var rest := path()
	rest.erase(id)
	return "" if Web.is_whole(rest, chef) else "Others grow from this one. Take those back first."


## Learns it, or gives its point back. Returns whether that worked.
func switch_passive(id: String) -> bool:
	var ids := path()
	if id in ids:
		if forget_problem(id) != "":
			return false
		ids.erase(id)
	elif learn_problem(id) != "":
		return false
	else:
		ids.append(id)
	paths[chef] = ids
	_grow()
	return true


func forget_all() -> void:
	paths.erase(chef)
	_grow()


## Some of them change what cooking does.
func _grow() -> void:
	cooking.bend(has_passive("one_pot"), int(Data.passives.passives.raw_food.levels) if has_passive("raw_food") else 0, has_passive("slow_cooker"))
	if not in_dungeon:
		refill_potions()
	grown.emit()


## A miniboss in a Spore's dungeon leaves the station of its biome, the first time. Yours at once.
## Returns the dish it's for, or "".
func find_bench(miniboss: String) -> String:
	for dish: String in Data.benches.benches:
		if Data.biomes[Data.benches.benches[dish].biome].miniboss == miniboss and dish not in cooking.benches:
			cooking.benches.append(dish)
			return dish
	return ""


## What a cleared room is worth. Those that filled up again are worth nothing.
func did(what: String) -> void:
	deeds += int(Data.passives.growth[what])


func restore_paths(from: Variant) -> void:
	paths.clear()
	for id: String in Data.chefs:
		var ids := Web.restored(from.get(id) if from is Dictionary else null, id, passive_points())
		if not ids.is_empty():
			paths[id] = ids
	_grow()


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
	var extra := Data.trait_of(item)
	if extra != "" and extra not in traits_found:
		traits_found.append(extra)
		trait_found.emit(extra)
	if in_dungeon:
		bag[item] = bag.get(item, 0) + count
	else:
		cooking.add(item, count)


## How strong the Host is, like the level of a Spore. Stronger with every page you win.
func host_level() -> int:
	return mini(int(Data.own_page.host.level) + host_wins, int(Data.spores.highest))


## The Mycelium wakes when the Critic is beaten. Having a Spore is enough too, for practice.
func is_mycelium_awake() -> bool:
	return critic_wins > 0 or not spores.is_empty() or not planted.is_empty() or not planted_boss.is_empty()


## No Spore above this is found yet. Levels 6 and up need a win against the Critic with a level 5 one.
func deepest() -> int:
	return int(Data.spores.highest if boss_level >= int(Data.spores.open_until) else Data.spores.open_until)


## The Curing Table comes along with the Spores it needs.
func can_cure() -> bool:
	return deepest() >= int(Data.balance.refine.spore_level)


## Prime ones without a trait that there are enough of, in the order of the data.
func curable() -> Array[String]:
	var items: Array[String] = []
	for id: String in Data.ingredients:
		var item := Data.make_item(id, 3)
		if cooking.count(item) >= int(Data.balance.refine.primes):
			items.append(item)
	return items


## The Spores that can be used for it, the lowest level first.
func curing_spores() -> Array[Dictionary]:
	var good := spores.filter(func(spore: Dictionary) -> bool: return not Spore.is_boss(spore) and int(spore.level) >= int(Data.balance.refine.spore_level))
	good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.level * 10 + a.mods.size() < b.level * 10 + b.mods.size())
	return good


## Several Primes and a Spore become one with a trait. Returns it, or "" if that can't be done.
func cure(rng: RandomNumberGenerator, item: String, spore: Dictionary) -> String:
	if not can_cure() or item not in curable() or not curing_spores().any(func(one: Dictionary) -> bool: return is_same(one, spore)):
		return ""
	for i in spores.size():
		if is_same(spores[i], spore):
			spores.remove_at(i)
			break
	for i in int(Data.balance.refine.primes):
		cooking.remove(item)
	var cured := Loot.with_trait(rng, item, spore, true)
	collect(cured, 1)
	return cured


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
	_grow()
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
	return secondary if dish == "appetizer" else fitted("head")


## Main Dish goes with the primary weapon, and Appetizer with the secondary.
func weapon(dish: String) -> Dictionary:
	var key := secondary if dish == "appetizer" else fitted("head") + "/" + fitted("handle")
	if not _made.has(key):
		_made[key] = Data.weapons[secondary] if dish == "appetizer" else _put_together(fitted("head"), Data.parts.handles[fitted("handle")])
	if rooted == 1.0:
		return _made[key]
	var far := "%s/%s" % [key, rooted]
	if not _made.has(far):
		_made[far] = _made[key].duplicate()
		_lengthen(_made[far], rooted)
	return _made[far]


## A head on a handle.
static func _put_together(head: String, grip: Dictionary) -> Dictionary:
	var made: Dictionary = Data.weapons[head].duplicate()
	_lengthen(made, grip.get("reach", 1.0))
	made.interval *= grip.get("interval", 1.0)
	if made.has("hold"):
		made.hold *= grip.get("interval", 1.0)
	if grip != Data.parts.handles[Data.parts.start.handle]:
		made.name = "%s %s" % [grip.name, made.name]
	return made


static func _lengthen(made: Dictionary, times: float) -> void:
	for what: String in ["forward", "radius"] if made.kind == "swing" else ["range", "distance"]:
		if made.has(what):
			made[what] *= times


## What a chef has on their weapon: a "head", "handle" or "temper".
func fitted(what: String, who: String = "") -> String:
	who = chef if who == "" else who
	var first: String = Data.chefs[who].primary if what == "head" else Data.parts.start[what]
	return builds.get(who, {}).get(what, first)


func handle() -> Dictionary:
	return Data.parts.handles[fitted("handle")]


func temper() -> Dictionary:
	return Data.parts.tempers[fitted("temper")]


func has_part(part: String) -> bool:
	var id := part.get_slice("/", 1)
	return part in parts or id in Data.parts.start.values() or Data.chefs.values().any(func(one: Dictionary) -> bool: return one.primary == id)


## The grindstone is there from the first one on.
func has_parts() -> bool:
	return not parts.is_empty() or iron > 0


## All parts this chef could have of a kind, the first one first.
func choices_of(what: String) -> Array[String]:
	var ids: Array = Data.heads(chef) if what == "head" else Data.parts[what + "s"].keys()
	var all: Array[String] = []
	all.assign(ids.map(func(id: String) -> String: return what + "/" + id))
	return all


## Swapping is free, but only in the kitchen. Returns whether it worked.
func fit(part: String) -> bool:
	var what := part.get_slice("/", 0)
	if in_dungeon or not has_part(part) or part not in choices_of(what):
		return false
	if not builds.has(chef):
		builds[chef] = {}
	builds[chef][what] = part.get_slice("/", 1)
	loadout_changed.emit()
	return true


## Yours at once, even if you don't make it home. One you have already melts into iron.
func find_part(part: String) -> void:
	var is_new := not has_part(part)
	if is_new:
		parts.append(part)
	else:
		iron += 1
	part_found.emit(part, is_new)


## What a "head" or "handle" that drops now is. Any of this chef's, or once they have them all, one
## that another chef is missing. "" if nobody misses anything.
func roll_part(rng: RandomNumberGenerator, what: String) -> String:
	var pool := choices_of(what).slice(1)
	if pool.all(has_part):
		pool.clear()
		for who: String in Data.chefs if what == "head" else {}:
			pool.append_array(Data.heads(who).map(func(id: String) -> String: return "head/" + id).filter(func(part: String) -> bool: return not has_part(part)))
	return "" if pool.is_empty() else pool[rng.randi() % pool.size()]


## In iron, or 0 for what can't be bought.
static func price(part: String) -> int:
	return int(Data.parts.iron.get(part.get_slice("/", 0), 0))


func buy_part(part: String) -> bool:
	if has_part(part) or price(part) == 0 or iron < price(part) or part not in choices_of(part.get_slice("/", 0)):
		return false
	iron -= price(part)
	parts.append(part)
	return true


## The Prime ingredients without a trait that a temper can be made of: those that protect from it.
func tempering(kind: String) -> Array[String]:
	var items: Array[String] = []
	for id: String in Data.ingredients:
		var item := Data.make_item(id, 3)
		if cooking.count(item) > 0 and suits(id, kind):
			items.append(item)
	return items


static func suits(id: String, kind: String) -> bool:
	return Data.ingredients[id].effects.values().any(func(effect: Dictionary) -> bool: return effect.get("stats", {}).has(Data.elements.kinds[kind].stat))


## The Spores with that element, the lowest level first.
func tempering_spores(kind: String) -> Array[Dictionary]:
	var good := spores.filter(func(spore: Dictionary) -> bool: return not Spore.is_boss(spore) and Spore.has_kind(spore, kind))
	good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.level * 10 + a.mods.size() < b.level * 10 + b.mods.size())
	return good


## Uses up the ingredients and the Spore. It's there for every chef, for good.
func make_temper(kind: String, items: Array[String], spore: Dictionary) -> bool:
	var part := "temper/" + kind
	if has_part(part) or not Data.parts.tempers.has(kind) or items.size() != int(Data.parts.primes):
		return false
	if items.any(func(item: String) -> bool: return item not in tempering(kind) or cooking.count(item) < items.count(item)):
		return false
	if not tempering_spores(kind).any(func(one: Dictionary) -> bool: return is_same(one, spore)):
		return false
	for i in spores.size():
		if is_same(spores[i], spore):
			spores.remove_at(i)
			break
	for item in items:
		cooking.remove(item)
	parts.append(part)
	return true


## Skips what no longer exists or isn't theirs.
func restore_parts(from: Variant, metal: Variant, put_together: Variant) -> void:
	parts.clear()
	builds.clear()
	iron = maxi(int(metal), 0) if metal is float or metal is int else 0
	for part: Variant in from if from is Array else []:
		if part is String and not Data.part_about(part).is_empty() and not has_part(part):
			parts.append(part)
	for who: String in Data.chefs:
		var saved: Variant = put_together.get(who) if put_together is Dictionary else null
		for what: String in ["head", "handle", "temper"]:
			var part := "%s/%s" % [what, saved.get(what, "") if saved is Dictionary else ""]
			if Data.part_about(part).is_empty() or not has_part(part) or (what == "head" and part.get_slice("/", 1) not in Data.heads(who)):
				continue
			if not builds.has(who):
				builds[who] = {}
			builds[who][what] = part.get_slice("/", 1)
	loadout_changed.emit()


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
	dungeon = {}
	cooking.clear_meal()
	return keep


## A player stat with the current meal applied.
func stat(stat_name: String) -> float:
	var value: float = Data.balance.player.stats[stat_name] + cooking.bonus(stat_name)
	return maxf(value, Data.balance.player.least_health) if stat_name == "max_health" else value


## Percent of a kind of damage that you ignore here. The deepest dungeons take some away.
func defense(kind: String) -> float:
	return minf(stat(Data.elements.kinds[kind].stat) - dungeon.get("sap", 0.0), Data.elements.most)


func evasion() -> float:
	return minf(stat("evasion"), Data.elements.most_evasion)


func twist(dish: String, id: String) -> float:
	return cooking.twist(dish, id)


func refill_potions() -> void:
	potions = 0 if has_passive("raw_food") else int(stat("potion_charges"))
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
	if dish == "main_dish" and temper().has("effect") and temper().effect not in effects:
		effects.append(temper().effect)
	return effects
