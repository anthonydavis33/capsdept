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
	for item: String in cooking.slotted.values():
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
		"known": cooking.known.keys(),
		"known_reactions": cooking.known_reactions.keys(),
		"known_mixes": cooking.known_mixes.keys(),
		"pages": cooking.pages.keys(),
		"favor": run.favor,
		"rumor": run.rumor,
		"chef": run.chef,
		"secondary": run.home_secondary,
		"unlocked": run.unlocked,
		"critic_wins": run.critic_wins,
		"boss_level": run.boss_level,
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
	run.restore_loadout(str(content.get("chef", "")), str(content.get("secondary", "")), content.get("unlocked", []))
	run.cooking.restore(content.stock, content.get("meal", {}), content.get("known", []), content.get("known_reactions", []), content.get("known_mixes", []), content.get("pages", content.get("tomes", [])))
	run.favor = {}
	run.rumor = content.get("rumor", false) == true
	var favor: Variant = content.get("favor", {})
	if favor is Dictionary and favor.get("guest") in Data.balance.pages.guests and favor.get("ingredient") in RunState.favor_ingredients():
		run.favor = favor
	return true
