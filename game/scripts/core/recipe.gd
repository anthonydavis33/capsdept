extends RefCounted
## Works out what a set of slotted items does, dish by dish, including reactions.

const Data := preload("res://scripts/core/data.gd")

const WHOLE := ["potion_charges", "room_block"]


## {dish: {"stats", "grants", "lasting", "reactions"}} for each dish with something in it.
## Only the listed reactions are considered, so a preview can leave out undiscovered ones.
static func totals(contents: Dictionary[String, String], reactions: Array) -> Dictionary:
	var sums := {}
	for dish: Dictionary in Data.dishes:
		var items: Array[String] = []
		for slot in Data.slots:
			if contents.has(slot) and Data.dish_of(slot) == dish.id:
				items.append(contents[slot])
		if not items.is_empty():
			sums[dish.id] = _dish(dish.id, items, reactions)
	return sums


static func _dish(dish: String, items: Array[String], reactions: Array) -> Dictionary:
	var stats := {}
	var grants: Array[String] = []
	var amplify := 0.0
	var lasting := 1.0
	var fired: Array[String] = []
	for item in items:
		var effect := Data.effect_in(item, dish)
		_add_stats(stats, effect.stats)
		_add_grants(grants, effect.grants)
		amplify += effect.amplify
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
	if dish == "drink":
		_add_stats(stats, {"potion_charges": 1})
	return {"stats": stats, "grants": grants, "lasting": lasting, "reactions": fired}


## A reaction needs all its tags, nothing that blocks it, and at least two items that take part.
static func reacts(id: String, dish: String, items: Array[String]) -> bool:
	var reaction: Dictionary = Data.reactions[id]
	if reaction.has("dishes") and dish not in reaction.dishes:
		return false
	var any_of: Array = reaction.get("any_of", [])
	var present: Array = []
	var taking_part := 0
	for item in items:
		var tags: Array = Data.ingredient_of(item).food_tags
		present.append_array(tags)
		if tags.any(func(tag: String) -> bool: return tag in reaction.tags or tag in any_of):
			taking_part += 1
	var has_tag := func(tag: String) -> bool: return tag in present
	return (taking_part >= 2 and reaction.tags.all(has_tag) and (any_of.is_empty() or any_of.any(has_tag))
			and not reaction.get("blocked_by", []).any(has_tag))


static func describe(dish: String, sum: Dictionary) -> String:
	var parts := _parts(dish, sum.stats, sum.grants)
	for id: String in sum.reactions:
		parts.append("%s!" % Data.reactions[id].name)
	return "no effect yet" if parts.is_empty() else ", ".join(parts)


static func describe_item(item: String, dish: String) -> String:
	var effect := Data.effect_in(item, dish)
	var parts := _parts(dish, effect.stats, effect.grants)
	if effect.amplify != 0.0:
		parts.append("%+d%% to dish" % effect.amplify)
	if parts.is_empty():
		return "Just a potion" if dish == "drink" else "No effect yet"
	return ", ".join(parts)


static func _parts(dish: String, stats: Dictionary, grants: Array) -> Array[String]:
	var parts: Array[String] = []
	if not grants.is_empty():
		var verbs := grants.map(func(grant: String) -> String: return Data.balance.effects[grant].verb)
		for entry: Dictionary in Data.dishes:
			if entry.id == dish:
				parts.append(entry.grant_text % ", ".join(verbs))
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
