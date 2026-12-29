extends RefCounted
## A page you wrote yourself: {"name", "dish", "ingredients": [3 ids], "first", "second"}. Cooked, it does
## what those two recipes do, the second one at half strength. The Host takes every new one, and
## fights you with it. Numbers are in own_page.json.

const Data := preload("res://scripts/core/data.gd")
const COUNT := 3  # ingredients


static func make(dish: String, ingredients: Array, first: String, second: String) -> Dictionary:
	return {"name": name_of(first, second), "dish": dish, "ingredients": ingredients.duplicate(), "first": first, "second": second}


## Half of each name, unless that is a recipe already.
static func name_of(first: String, second: String) -> String:
	if not Data.twists.recipes.has(first) or not Data.twists.recipes.has(second):
		return ""
	var one: PackedStringArray = Data.twists.recipes[first].name.split(" ")
	var other: PackedStringArray = Data.twists.recipes[second].name.split(" ")
	var made := "%s %s" % [one[0], other[-1]]
	if one[0] == other[-1] or Data.twists.recipes.values().any(func(recipe: Dictionary) -> bool: return recipe.name == made):
		made = "%s %s" % [one[-1], other[0]]
	return made


## What a recipe does when it's written second.
static func half(id: String) -> Dictionary:
	var rules: Dictionary = Data.twists.recipes[id].duplicate()
	rules.merge(Data.own_page.half[id], true)
	return rules


static func text(page: Dictionary) -> String:
	return "%s. And at half strength: %s." % [_sentence(Data.twists.recipes[page.first].text), Data.twists.recipes[page.second].text]


static func _sentence(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)


## Whether they all have a slot in that dish at once.
static func fit_together(dish: String, ids: Array) -> bool:
	return _fits(Data.slots.filter(func(slot: String) -> bool: return Data.dish_of(slot) == dish), ids)


static func _fits(open: Array, ids: Array) -> bool:
	if ids.is_empty():
		return true
	for slot: String in open:
		if Data.fits(Data.make_item(ids[0], 1), slot):
			if _fits(open.filter(func(other: String) -> bool: return other != slot), ids.slice(1)):
				return true
	return false


## Why it can't be written like that, or "".
static func problem(page: Dictionary, others: Array) -> String:
	if not Data.dishes.any(func(dish: Dictionary) -> bool: return dish.id == page.dish):
		return "Choose a dish."
	var ids: Array = page.ingredients
	if ids.size() != COUNT:
		return "Choose %d ingredients." % COUNT
	if ids.any(func(id: Variant) -> bool: return not Data.ingredients.has(id) or id in Data.rare() or ids.count(id) > 1) or not fit_together(page.dish, ids):
		return "Those don't fit in one %s." % Data.dish_name(page.dish)
	for id: String in Data.twists.recipes:
		var recipe: Dictionary = Data.twists.recipes[id]
		if recipe.get("dish", "") == page.dish and recipe.ingredients.all(func(one: String) -> bool: return one in ids):
			return "That is %s already." % recipe.name
	for other: Dictionary in others:
		if other.dish == page.dish and other.ingredients.all(func(one: String) -> bool: return one in ids):
			return "You wrote that one before: %s." % other.name
	if not Data.twists.recipes.has(page.first):
		return "Choose what it does."
	if not Data.twists.recipes.has(page.second):
		return "Choose what else it does, at half strength."
	return "" if page.first != page.second else "Choose two different recipes."


## A usable copy of what a save holds, or {}.
static func restored(from: Variant) -> Dictionary:
	if not from is Dictionary or not from.get("ingredients") is Array:
		return {}
	var page := make(str(from.get("dish", "")), from.ingredients, str(from.get("first", "")), str(from.get("second", "")))
	return page if problem(page, []) == "" else {}


## One that nobody wrote, for practice.
static func sample(rng: RandomNumberGenerator) -> Dictionary:
	var recipes: Array = Data.twists.recipes.keys()
	var ids := Data.pantry()
	while true:
		var page := make(Data.dishes[rng.randi() % Data.dishes.size()].id, range(COUNT).map(func(_i: int) -> String: return ids[rng.randi() % ids.size()]),
				recipes[rng.randi() % recipes.size()], recipes[rng.randi() % recipes.size()])
		if problem(page, []) == "":
			return page
	return {}


## Enemies are made by the name of their kind, so the page goes along in there: "host:popcorn:curry:side:egg,corn,salt".
static func to_kind(who: String, page: Dictionary) -> String:
	return ":".join([who, page.first, page.second, page.dish, ",".join(page.ingredients)])


static func of_kind(kind: String) -> Dictionary:
	var parts := kind.split(":")
	return make(parts[3], Array(parts[4].split(",")), parts[1], parts[2])
