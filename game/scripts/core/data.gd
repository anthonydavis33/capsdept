extends RefCounted
## Loads the JSON data and answers questions about it.
## An item is a String "ingredient:quality" ("pepper:2"), so each quality stacks separately.
## A slot is a String "dish/type/index" ("main_dish/spice/0").

## Distances and speeds in the data are in hundredths of a metre.
const UNITS_PER_METRE := 100.0
const QUALITY_PREFIX: Array[String] = ["", "Table ", "", "Prime "]

static var dishes: Array = _read("dishes")
static var ingredients: Dictionary = _read("ingredients")
static var balance: Dictionary = _read("balance")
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


static func metres(units: float) -> float:
	return units / UNITS_PER_METRE


static func make_item(id: String, quality: int) -> String:
	return "%s:%d" % [id, quality]


static func ingredient_of(item: String) -> Dictionary:
	return ingredients.get(item.get_slice(":", 0), {})


static func quality_of(item: String) -> int:
	return int(item.get_slice(":", 1))


static func is_item(item: String) -> bool:
	return not ingredient_of(item).is_empty() and quality_of(item) in [1, 2, 3]


static func item_name(item: String) -> String:
	return QUALITY_PREFIX[quality_of(item)] + str(ingredient_of(item).name)


static func dish_of(slot: String) -> String:
	return slot.get_slice("/", 0)


static func type_of(slot: String) -> String:
	return slot.get_slice("/", 1)


static func fits(item: String, slot: String) -> bool:
	return is_item(item) and slot in slots and type_of(slot) in ingredient_of(item).fits


## What an item does in a slot's dish: {"stats": {name: amount}, "grants": [effect]}.
## Quality scales the stats only.
static func effect_in(item: String, slot: String) -> Dictionary:
	var entry: Dictionary = ingredient_of(item).effects.get(dish_of(slot), {})
	var stats := {}
	for stat: String in entry.get("stats", {}):
		stats[stat] = float(entry.stats[stat][quality_of(item) - 1])
	return {"stats": stats, "grants": entry.get("grants", [])}
