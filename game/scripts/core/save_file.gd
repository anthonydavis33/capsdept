extends RefCounted
## Saves stock, discoveries, the current meal, the chef, unlocked weapons and Spores as JSON.
## Never saves the run bag or a weapon found on the way: quitting during a run loses them.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const Spore := preload("res://scripts/core/spore.gd")
const RunState := preload("res://scripts/core/run_state.gd")


## At the start of a run the meal is saved as gone, so quitting can't bring it back.
static func store(run: RunState, path: String, with_meal: bool) -> bool:
	var cooking: Cooking = run.cooking
	var stock := cooking.stock.duplicate()
	var cooked := {}
	for slot: String in cooking.slotted:
		var item: String = cooking.slotted[slot]
		var dish := Data.dish_of(slot)
		if cooking.cooked.has(dish):  # stays as it is, or quitting would give you another try
			cooked.get_or_add(dish, {"result": cooking.cooked[dish], "items": {}}).items[slot] = item
		else:
			stock[item] = stock.get(item, 0) + 1
	# Nothing stays planted, so those go back too.
	for item in run.fed:
		stock[item] = stock.get(item, 0) + 1
	var spores := run.spores.duplicate()
	for planted: Dictionary in [run.planted, run.planted_boss]:
		if not planted.is_empty():
			spores.append(planted)
	var content := {
		"version": 1,
		"stock": stock,
		"meal": cooking.meal if with_meal else {},
		"last_meal": cooking.last_meal if with_meal or cooking.meal.is_empty() else cooking.meal,
		"last_served": cooking.last_served if with_meal or cooking.meal.is_empty() else cooking.served,
		"cooked": cooked,
		"served": cooking.served if with_meal else {},
		"benches": cooking.benches,
		"known": cooking.known.keys(),
		"known_reactions": cooking.known_reactions.keys(),
		"known_mixes": cooking.known_mixes.keys(),
		"pages": cooking.pages.keys(),
		"favor": run.favor,
		"rumor": run.rumor,
		"deeds": run.deeds,
		"paths": run.paths,
		"traits_found": run.traits_found,
		"reducing": cooking.reducing,
		"parts": run.parts,
		"iron": run.iron,
		"builds": run.builds,
		"chef": run.chef,
		"secondary": run.home_secondary,
		"unlocked": run.unlocked,
		"critic_wins": run.critic_wins,
		"boss_level": run.boss_level,
		"own_pages": cooking.own_pages,
		"taken_page": cooking.taken,
		"host_wins": run.host_wins,
		"longest_table": run.longest_table,
		"spores": spores,
		"nights": run.nights,
	}
	# Written beside the old save first, so a crash can't leave half a file.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Could not save to %s" % path)
		return false
	file.store_string(JSON.stringify(content, "\t"))
	file.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK


## False if there is no usable save. An unreadable one is kept as .broken.
static func restore(run: RunState, path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	var parsed := json.parse(FileAccess.get_file_as_string(path))
	if parsed != OK or not json.data is Dictionary or not json.data.get("stock") is Dictionary:
		push_warning("Could not read the save. Kept it as %s.broken" % path)
		DirAccess.rename_absolute(path, path + ".broken")
		return false
	var content: Dictionary = json.data
	run.critic_wins = maxi(int(content.get("critic_wins", 0)), 0)
	run.nights = clampi(int(content.get("nights", RunState.ALL_OPEN)), 0, RunState.ALL_OPEN)
	run.spores.clear()
	run.boss_level = clampi(int(content.get("boss_level", 0)), 0, int(Data.spores.highest))
	run.use_spore()
	run.use_boss_spore()
	for saved: Variant in content.get("spores", []):
		var spore := Spore.restored(saved)
		if not spore.is_empty():
			run.spores.append(spore)
	if run.critic_wins > 0 and not content.has("spores"):  # beaten before there were any
		run.spores.append(Spore.first())
	run.restore_parts(content.get("parts"), content.get("iron", 0), content.get("builds"))
	run.restore_loadout(str(content.get("chef", "")), str(content.get("secondary", "")), content.get("unlocked", []))
	run.host_wins = maxi(int(content.get("host_wins", 0)), 0)
	run.longest_table = maxi(int(content.get("longest_table", 0)), 0)
	run.cooking.restore_own(content.get("own_pages"), content.get("taken_page"))
	run.cooking.restore(content.stock, content.get("meal", {}), content.get("known", []), content.get("known_reactions", []), content.get("known_mixes", []), content.get("pages", content.get("tomes", [])))
	run.cooking.restore_last(content.get("last_meal"), content.get("last_served"))
	run.cooking.restore_cooked(content.get("cooked"), content.get("served"))
	run.cooking.benches.clear()
	for dish: Variant in content.get("benches", []):
		if Data.benches.benches.has(dish) and dish not in run.cooking.benches:
			run.cooking.benches.append(dish)
	run.traits_found.clear()
	for id: Variant in content.get("traits_found", []):
		if Data.traits.traits.has(id) and id not in run.traits_found:
			run.traits_found.append(id)
	run.cooking.reducing = content.get("reducing", run.critic_wins > 0 or _has_met_miniboss(run.cooking)) == true
	# Saves from before there were passives count what they show of it.
	run.deeds = maxi(int(content.get("deeds", run.critic_wins * int(Data.passives.growth.boss))), 0)
	run.restore_paths(content.get("paths", {}))
	run.favor = {}
	run.rumor = content.get("rumor", false) == true
	var favor: Variant = content.get("favor", {})
	if favor is Dictionary and favor.get("guest") in Data.balance.pages.guests and favor.get("ingredient") in RunState.favor_ingredients():
		run.favor = favor
	return true


## For saves from before that was remembered: each has an ingredient found nowhere else.
static func _has_met_miniboss(cooking: Cooking) -> bool:
	for biome: Dictionary in Data.biomes.values():
		var id: String = Data.balance.enemies[biome.miniboss].ingredient
		if cooking.stock.keys().any(func(item: String) -> bool: return item.get_slice(":", 0) == id) or cooking.known.keys().any(func(key: String) -> bool: return key.get_slice("/", 0) == id):
			return true
	return false
