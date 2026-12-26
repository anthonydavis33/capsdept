extends RefCounted
## Saves stock, discoveries and an uneaten-up meal as JSON.
## Never saves the run bag: quitting during a run loses it.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")


## At the start of a run the meal is saved as gone, so quitting can't bring it back.
static func store(cooking: Cooking, path: String, with_meal: bool) -> bool:
	var stock := cooking.stock.duplicate()
	for item: String in cooking.slotted.values():
		stock[item] = stock.get(item, 0) + 1
	var content := {
		"version": 1,
		"stock": stock,
		"meal": cooking.meal if with_meal else {},
		"known": cooking.known.keys(),
		"known_reactions": cooking.known_reactions.keys(),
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
static func restore(cooking: Cooking, path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	var parsed := json.parse(FileAccess.get_file_as_string(path))
	if parsed != OK or not json.data is Dictionary or not json.data.get("stock") is Dictionary:
		push_warning("Could not read the save. Kept it as %s.broken" % path)
		DirAccess.rename_absolute(path, path + ".broken")
		return false
	var content: Dictionary = json.data
	cooking.restore(content.stock, content.get("meal", {}), content.get("known", []), content.get("known_reactions", []))
	return true
