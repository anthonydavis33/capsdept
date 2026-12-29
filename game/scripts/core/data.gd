extends RefCounted
## Loads the JSON data and answers questions about it.
## An item is a String "ingredient:quality" ("pepper:2"), so each quality stacks separately. A Prime
## one can have a trait as well ("pepper:3:heirloom").
## A slot is a String "dish/type/index" ("main_dish/spice/0").

## Distances and speeds in the data are in hundredths of a tile.
const UNITS_PER_TILE := 100.0
const TILE_PIXELS := 32.0
const ROOM_HALF := Vector2i(19, 10)  # from the middle of a room to its walls, in tiles. This fills the screen.
const QUALITY_PREFIX: Array[String] = ["", "Table ", "", "Prime "]

const QUALITY_COLORS: Array[Color] = [Color.WHITE, Color("d8d2c6"), Color("6fc3ff"), Color("ffd24a")]

static var testing := OS.is_debug_build()  # the F keys, which a game you send to someone does not have
static var dishes: Array = _read("dishes")
static var ingredients: Dictionary = _read("ingredients")
static var reactions: Dictionary = _read("reactions")
static var balance: Dictionary = _read("balance")
static var chefs: Dictionary = _read("chefs")
static var weapons: Dictionary = _read("weapons")
static var feel: Dictionary = _read("feel")
static var twists: Dictionary = _read("twists")
static var biomes: Dictionary = _read("biomes")
static var spores: Dictionary = _read("spores")
static var guardians: Dictionary = _read("guardians")  # who keeps the page of each recipe, see guardian.gd
static var own_page: Dictionary = _read("own_page")  # the page you write, the Host and the Long Table
static var story: Dictionary = _read("story")  # the chapters of the book, and what a mended page brings back
static var passives: Dictionary = _read("passives")  # see web.gd
static var elements: Dictionary = _read("elements")  # kinds of damage, and what protects from them
static var parts: Dictionary = _read("parts")  # handles and tempers. Heads are primaries in weapons.json.
static var benches: Dictionary = _read("benches")  # the five stations with a minigame, by dish
static var traits: Dictionary = _read("traits")  # what a Prime ingredient from a Spore can have on top
static var opening: Dictionary = _read("opening")  # the first night, see FloorPlan.first_night
static var tiles: Dictionary = _read("tiles")  # which picture of a tile set fits where, see room_art.gd
static var grown: Dictionary = _read("grown")  # rooms with high ground, in letters, see room.gd
static var moves: Dictionary = _read("moves")  # where the animations of a chef or enemy are on their sheet, see fighter.gd
static var effects: Dictionary = _read("effects")  # pictures that move, see effect.gd
static var slots: Array[String] = _all_slots()


static func _read(file: String) -> Variant:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	assert(parsed != null, "Could not read data/%s.json" % file)
	return parsed


static func _all_slots() -> Array[String]:
	var all: Array[String] = []
	for dish: Dictionary in dishes:
		for type: String in dish.slots:
			for i in int(dish.slots[type]):
				all.append("%s/%s/%d" % [dish.id, type, i])
	return all


static func pixels(units: float) -> float:
	return units / UNITS_PER_TILE * TILE_PIXELS


static func icon(item: String) -> Texture2D:
	return load("res://art/ingredients/%s.png" % item.get_slice(":", 0))


static func weapon_art(id: String) -> Texture2D:
	return load("res://art/weapons/%s.png" % id)


static func chef_art(id: String) -> Texture2D:
	return load("res://art/characters/%s.png" % id)


static func is_secondary(id: String) -> bool:
	return weapons.has(id) and weapons[id].slot == "secondary"


## The weapons a chef can have, the one they start with first.
static func heads(chef: String) -> Array[String]:
	var ids: Array[String] = [chefs[chef].primary]
	for id: String in weapons:
		if weapons[id].get("chef", "") == chef and id not in ids:
			ids.append(id)
	return ids


## A part is "head/<weapon>", "handle/<id>" or "temper/<id>".
static func part_about(part: String) -> Dictionary:
	var id := part.get_slice("/", 1)
	match part.get_slice("/", 0):
		"head":
			return weapons.get(id, {}) if not is_secondary(id) else {}
		"handle":
			return parts.handles.get(id, {})
		"temper":
			return parts.tempers.get(id, {})
	return {}


static func part_art(part: String) -> Texture2D:
	var id := part.get_slice("/", 1)
	return weapon_art(id) if part.begins_with("head/") else load("res://art/parts/%s.png" % id)


static func make_item(id: String, quality: int, trait_id: String = "") -> String:
	return "%s:%d" % [id, quality] + (":" + trait_id if trait_id != "" else "")


## Of an item, or "".
static func trait_of(item: String) -> String:
	return item.get_slice(":", 2) if item.count(":") == 2 else ""


## What its trait does, or "".
static func trait_text(item: String) -> String:
	return "" if trait_of(item) == "" else str(traits.traits[trait_of(item)].text)


## Of its trait, or else of its quality.
static func item_color(item: String) -> Color:
	return QUALITY_COLORS[quality_of(item)] if trait_of(item) == "" else Color(str(traits.traits[trait_of(item)].color))


## What reactions look at. A trait can add one.
static func tags_of(item: String) -> Array:
	var tags: Array = ingredient_of(item).food_tags
	var extra: String = traits.traits[trait_of(item)].get("tag", "") if trait_of(item) != "" else ""
	return tags + [extra] if extra != "" and extra not in tags else tags


static func ingredient_of(item: String) -> Dictionary:
	return ingredients.get(item.get_slice(":", 0), {})


static func quality_of(item: String) -> int:
	return int(item.get_slice(":", 1))


## Ingredients you start with, and that any enemy can drop. The rest only come from their own enemy.
static func pantry() -> Array[String]:
	var ids: Array[String] = []
	for id: String in ingredients:
		if not ingredients[id].get("found_only", false):
			ids.append(id)
	return ids


## Those that only drop from some level of Spore up, or only the ones that a level has.
static func rare(level: int = 100) -> Array[String]:
	var ids: Array[String] = []
	for id: String in ingredients:
		if ingredients[id].has("rare") and level >= int(ingredients[id].rare):
			ids.append(id)
	return ids


## The biome an ingredient comes from, or "" for rare ones.
static func biome_of(item: String) -> String:
	var id := item.get_slice(":", 0)
	for biome: String in biomes:
		var place: Dictionary = biomes[biome]
		if id in place.pantry or (place.enemies + [place.miniboss]).any(func(kind: String) -> bool: return balance.enemies[kind].ingredient == id):
			return biome
	return ""


static func is_item(item: String) -> bool:
	if ingredient_of(item).is_empty() or quality_of(item) not in [1, 2, 3]:
		return false
	return item.count(":") == 1 or (item.count(":") == 2 and quality_of(item) == 3 and traits.traits.has(trait_of(item)))


static func item_name(item: String) -> String:
	var extra := trait_of(item)
	return (QUALITY_PREFIX[quality_of(item)] if extra == "" else str(traits.traits[extra].name) + " ") + str(ingredient_of(item).name)


static func dish_name(dish: String) -> String:
	for entry: Dictionary in dishes:
		if entry.id == dish:
			return entry.name
	return dish


static func dish_of(slot: String) -> String:
	return slot.get_slice("/", 0)


static func type_of(slot: String) -> String:
	return slot.get_slice("/", 1)


static func fits(item: String, slot: String) -> bool:
	return is_item(item) and slot in slots and type_of(slot) in ingredient_of(item).fits


## A form ("ricochet") or a flavor ("sticky") from twists.json.
static func twist(id: String) -> Dictionary:
	return twists.forms[id] if twists.forms.has(id) else twists.flavors[id]


## How far a form or flavor goes at a level, such as how many ricochets. 0 without it.
static func twist_value(id: String, level: int, limit_times: float = 1.0) -> float:
	return minf(twist(id).from + twist(id).per_level * level, twist(id).limit * limit_times) if level > 0 else 0.0


static func twist_text(id: String, level: int) -> String:
	return twist(id).text % twist_value(id, level)


## A mix is a form with a flavor ("ricochet/sticky"), or a recipe ("popcorn").
static func all_mixes() -> Array[String]:
	var all: Array[String] = []
	all.assign(twists.recipes.keys())
	for form: String in twists.forms:
		for id: String in ingredients:
			var flavor := flavor_of(id, "dessert" if form == "ghost" else "main_dish")
			if flavor != "":
				all.append(form + "/" + flavor)
	return all


## The dishes it can be made in.
static func mix_dishes(mix: String) -> Array[String]:
	if mix.begins_with("ghost/"):
		return ["dessert"]
	if twists.recipes.has(mix) and twists.recipes[mix].has("dish"):
		return [twists.recipes[mix].dish]
	return ["main_dish", "appetizer"]


## The ingredients that make it.
static func mix_ingredients(mix: String) -> Array[String]:
	var ids: Array[String] = []
	if twists.recipes.has(mix) and twists.recipes[mix].has("ingredients"):
		ids.assign(twists.recipes[mix].ingredients)
		return ids
	var parts: Array = Array(mix.split("/")) if "/" in mix else twists.recipes[mix].forms + twists.recipes[mix].flavors
	for part: String in parts:
		ids.append(twist(part).ingredient)
	return ids


## The trait a recipe needs: {"id", "on"}, the ingredient that must have it, or "" for any. {} for most.
static func mix_trait(mix: String) -> Dictionary:
	return twists.recipes[mix].get("trait", {}) if twists.recipes.has(mix) else {}


## What a trait comes from: the modifier of a Spore.
static func mod_of(trait_id: String) -> String:
	return traits.mods.find_key(trait_id)


## The names of what makes it, for people. With a trait first, and "?" for a hidden ingredient.
static func mix_names(mix: String, hidden: String = "") -> Array[String]:
	var names: Array[String] = []
	var needed := mix_trait(mix)
	for id in mix_ingredients(mix):
		var prefix := str(traits.traits[needed.id].name) + " " if needed.get("on", "") == id else ""
		names.append("?" if id == hidden else prefix + str(ingredients[id].name))
	if not needed.is_empty() and needed.on == "":
		names.append("%s anything" % traits.traits[needed.id].name)
	return names


static func mix_text(mix: String) -> String:
	if "/" not in mix:
		return "%s: %s" % [twists.recipes[mix].name, twists.recipes[mix].text]
	var flavor := mix.get_slice("/", 1)
	return "%s %s" % [twists.forms[mix.get_slice("/", 0)].moment, twist_text(flavor, 1)]


## What an ingredient does at the moment of a dish's form, or "". Drinks have no moment.
static func flavor_of(id: String, dish: String) -> String:
	if dish == "drink":
		return ""
	return ingredients[id].effects.get(dish, {}).get("flavor", ingredients[id].get("flavor", ""))


## What an item does in a dish: {"stats": {name: amount}, "grants": [effect], "form": id, "flavor": id,
## "amplify": percent, "deepen": levels for every form and flavor in the dish}.
## A list in the data is one number per quality. Quality never changes grants, and is
## the level of its form and flavor.
static func effect_in(item: String, dish: String) -> Dictionary:
	var entry: Dictionary = ingredient_of(item).effects.get(dish, {})
	var stats := {}
	for stat: String in entry.get("stats", {}):
		stats[stat] = _at_quality(entry.stats[stat], item)
	return {"stats": stats, "grants": entry.get("grants", []), "form": entry.get("form", ""),
			"flavor": flavor_of(item.get_slice(":", 0), dish), "amplify": _at_quality(entry.get("amplify", 0), item),
			"deepen": int(_at_quality(entry.get("deepen", 0), item))}


static func _at_quality(value: Variant, item: String) -> float:
	if value is not Array:
		return float(value)
	var beyond := maxi(quality_of(item) - 3, 0)  # a Fermented one gets better than Prime
	return float(value[mini(quality_of(item), 3) - 1]) + beyond * float(value[2] - value[1])
