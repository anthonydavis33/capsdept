extends RefCounted
## Works out what a set of slotted items does, dish by dish, including reactions.

const Data := preload("res://scripts/core/data.gd")

const WHOLE := ["potion_charges", "room_block"]
const LESS_IS_BETTER := ["dodge_cooldown"]


## {dish: {"stats", "grants", "forms", "flavors", "mixes", "lasting", "reactions"}} for each dish with something in it.
## Only the listed reactions are considered, so a preview can leave out undiscovered ones.
## Extras are items in the Main Dish without a slot, from a stockpot.
## Gifts are flavors that come from no ingredient: {dish: {flavor: level}}. Better adds levels to every form and flavor.
## Swaps turn flavors of the Main Dish into others: {flavor: flavor}.
## Results say how well each dish was cooked: {dish: number in benches.json}.
static func totals(contents: Dictionary[String, String], reactions: Array, extras: Array[String] = [], gifts: Dictionary = {}, better: int = 0, results: Dictionary = {}, swaps: Dictionary = {}) -> Dictionary:
	var sums := {}
	for dish: Dictionary in Data.dishes:
		var items: Array[String] = []
		if dish.id == "main_dish":
			items.append_array(extras)
		for slot in Data.slots:
			if contents.has(slot) and Data.dish_of(slot) == dish.id:
				items.append(contents[slot])
		if not items.is_empty():
			sums[dish.id] = _dish(dish.id, items, reactions, gifts.get(dish.id, {}), better, Data.benches.results[results.get(dish.id, 0)], swaps if dish.id == "main_dish" else {})
	return sums


static func _dish(dish: String, once: Array[String], reactions: Array, gifts: Dictionary, better: int, cooked: Dictionary, swaps: Dictionary) -> Dictionary:
	var items: Array[String] = []
	for item in once:
		for i in int(Data.traits.traits.heirloom.times) if Data.trait_of(item) == "heirloom" else 1:
			items.append(item)
	var stats := {}
	var grants: Array[String] = []
	var forms := {}  # id -> level, added up
	var flavors := {}
	var amplify := 0.0
	var deepen := better + int(cooked.levels)
	var lasting := 1.0
	var fired: Array[String] = []
	for item in items:
		var effect := Data.effect_in(item, dish)
		_add_stats(stats, effect.stats)
		_add_grants(grants, effect.grants)
		if effect.form != "":
			forms[effect.form] = forms.get(effect.form, 0) + Data.quality_of(item)
		if effect.flavor != "":
			flavors[effect.flavor] = flavors.get(effect.flavor, 0) + Data.quality_of(item)
		amplify += effect.amplify
		deepen += effect.deepen
	var turned := {}
	for id: String in flavors:
		turned[swaps.get(id, id)] = turned.get(swaps.get(id, id), 0) + flavors[id]
	flavors = turned
	for id: String in gifts:
		flavors[id] = flavors.get(id, 0) + gifts[id]
	for twists: Dictionary in [forms, flavors]:
		for id: String in twists:
			twists[id] += deepen
	for id: String in Data.reactions:
		if id in reactions and reacts(id, dish, items):
			fired.append(id)
			amplify += Data.reactions[id].get("amplify", 0.0)
			lasting += Data.reactions[id].get("lasting", 0.0) / 100.0
	# Salt and Curdled scale what the ingredients add, not the reactions or things that come whole.
	for stat: String in stats:
		if stat not in WHOLE:
			stats[stat] *= 1.0 + amplify / 100.0
	for id in fired:
		var extra: Dictionary = Data.reactions[id].get("stats", {}).duplicate()
		if extra.has("dish_damage"):
			extra["secondary_damage" if dish == "appetizer" else "attack_damage"] = extra.dish_damage
			extra.erase("dish_damage")
		_add_stats(stats, extra)
		_add_grants(grants, Data.reactions[id].get("grants", []))
	# Well cooked: whatever helps gets better, and what is bad about a dish stays as it is.
	for stat: String in stats:
		if stat not in WHOLE and (stats[stat] < 0.0) == (stat in LESS_IS_BETTER):
			stats[stat] *= 1.0 + cooked.percent / 100.0
	lasting *= 1.0 + cooked.percent / 100.0
	if dish == "drink":
		_add_stats(stats, {"potion_charges": 1})
	return {"stats": stats, "grants": grants, "forms": forms, "flavors": flavors, "mixes": mixes(forms, flavors, dish, items),
			"lasting": lasting, "reactions": fired}


## Every form with every flavor in the same dish, and the recipes. Some of those need a form and
## flavors, and the others need their exact ingredients in their own dish.
static func mixes(forms: Dictionary, flavors: Dictionary, dish: String = "", items: Array[String] = []) -> Array[String]:
	var found: Array[String] = []
	for form: String in forms:
		for flavor: String in flavors:
			found.append(form + "/" + flavor)
	for id: String in Data.twists.recipes:
		var recipe: Dictionary = Data.twists.recipes[id]
		if recipe.has("forms"):
			if forms.has_all(recipe.forms) and flavors.has_all(recipe.flavors):
				found.append(id)
		elif dish == recipe.dish and recipe.ingredients.all(func(needed: String) -> bool:
				return items.any(func(item: String) -> bool: return item.get_slice(":", 0) == needed)) and _has_trait(recipe, items):
			found.append(id)
	return found


static func _has_trait(recipe: Dictionary, items: Array[String]) -> bool:
	return not recipe.has("trait") or items.any(func(item: String) -> bool:
		return Data.trait_of(item) == recipe.trait.id and recipe.trait.on in ["", item.get_slice(":", 0)])


## A reaction needs all its tags, nothing that blocks it, and at least two items that take part.
static func reacts(id: String, dish: String, items: Array[String]) -> bool:
	var reaction: Dictionary = Data.reactions[id]
	if reaction.has("dishes") and dish not in reaction.dishes:
		return false
	var any_of: Array = reaction.get("any_of", [])
	var present: Array = []
	var taking_part := 0
	for item in items:
		var tags := Data.tags_of(item)
		present.append_array(tags)
		if tags.any(func(tag: String) -> bool: return tag in reaction.tags or tag in any_of):
			taking_part += 1
	var has_tag := func(tag: String) -> bool: return tag in present
	return (taking_part >= 2 and reaction.tags.all(has_tag) and (any_of.is_empty() or any_of.any(has_tag))
			and not reaction.get("blocked_by", []).any(has_tag))


## With a list of known mixes, the others are ???.
static func describe(dish: String, sum: Dictionary, known_mixes: Dictionary) -> String:
	var parts := _parts(dish, sum.stats, sum.grants, sum.forms, sum.flavors)
	for form: String in sum.forms:
		var does: Array[String] = []
		for flavor: String in sum.flavors:
			does.append(Data.twist_text(flavor, sum.flavors[flavor]) if known_mixes.has(form + "/" + flavor) else "???")
		if not does.is_empty():
			parts.append("%s %s" % [Data.twists.forms[form].moment, " and ".join(does)])
	for mix: String in sum.mixes:
		if known_mixes.has(mix) and Data.twists.recipes.has(mix):
			parts.append("%s!" % Data.twists.recipes[mix].name)
	for id: String in sum.reactions:
		parts.append("%s!" % Data.reactions[id].name)
	return "no effect yet" if parts.is_empty() else ", ".join(parts)


## Only the effects and stats, for a screen that shows forms and flavors itself.
static func numbers(dish: String, sum: Dictionary) -> String:
	return ", ".join(_parts(dish, sum.stats, sum.grants, {}, {}))


static func describe_item(item: String, dish: String) -> String:
	var effect := Data.effect_in(item, dish)
	var level := Data.quality_of(item)
	var parts := _parts(dish, effect.stats, effect.grants, {effect.form: level} if effect.form != "" else {}, {effect.flavor: level} if effect.flavor != "" else {})
	if effect.amplify != 0.0:
		parts.append("%+d%% to dish" % effect.amplify)
	if effect.deepen > 0:
		parts.append("%+d quality for every form and flavor here" % effect.deepen)
	if parts.is_empty():
		return "Just a potion" if dish == "drink" else "No effect yet"
	return ", ".join(parts)


static func _parts(dish: String, stats: Dictionary, grants: Array, forms: Dictionary, flavors: Dictionary) -> Array[String]:
	var parts: Array[String] = []
	var verbs := grants.map(func(grant: String) -> String: return Data.balance.effects[grant].verb)
	for id: String in forms:
		verbs.append(Data.twist_text(id, forms[id]))
	if not verbs.is_empty():
		for entry: Dictionary in Data.dishes:
			if entry.id == dish:
				parts.append(entry.grant_text % ", ".join(verbs))
	# Attacks need a form for their flavors to do anything, but dashing and walking always count.
	if dish in ["dessert", "side"] and not flavors.is_empty():
		var does := flavors.keys().map(func(id: String) -> String: return Data.twist_text(id, flavors[id]))
		parts.append("%s %s" % [Data.twists.dash_moment if dish == "dessert" else Data.twists.step_moment, " and ".join(does)])
	for stat: String in stats:
		var text: String = Data.balance.stat_text[stat]
		parts.append(text % (stats[stat] if ".2f" in text else roundi(stats[stat])))
	return parts


static func _add_stats(to: Dictionary, more: Dictionary) -> void:
	for stat: String in more:
		to[stat] = to.get(stat, 0.0) + float(more[stat])


static func _add_grants(to: Array[String], more: Array) -> void:
	for grant: String in more:
		if grant not in to:
			to.append(grant)
