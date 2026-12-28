extends RefCounted
## What an enemy drops: always its own ingredient, sometimes more from its biome's pantry, with
## better quality the deeper the room. Now and then a secondary weapon.

const Data := preload("res://scripts/core/data.gd")


## Rules are those of the dungeon, see spore.gd.
static func roll(rng: RandomNumberGenerator, depth: int, own: String, elite: bool = false, biome: String = "", rules: Dictionary = {}) -> Array[String]:
	var drops: Dictionary = Data.balance.drops
	var pantry := Data.pantry()
	if biome != "":
		pantry.assign(Data.biomes[biome].pantry)
	var items: Array[String] = []
	var amount := rng.randi_range(int(drops.min), int(drops.max))
	if elite:
		amount += int(Data.balance.floor.elite_extra_drops)
		depth += int(Data.balance.floor.elite_drop_depth)
	var extra: float = rules.get("extra", 0.0)
	if biome != "" and rules.get("favored", "") == biome:
		extra += Data.spores.mods.overgrown.extra
	if extra > 0.0:
		amount += int(extra / 100.0) + int(rng.randf() * 100.0 < fmod(extra, 100.0))
	for i in amount:
		var quality := rng.rand_weighted(quality_weights(depth, rules.get("luck", 0.0))) + 1
		items.append(with_trait(rng, Data.make_item(own if i == 0 else pantry[rng.randi() % pantry.size()], quality), rules))
	return items


## Now and then something that only exists in the harder dungeons, or "".
static func roll_rare(rng: RandomNumberGenerator, depth: int, rules: Dictionary, who: String) -> String:
	var ids := Data.rare(rules.level)
	if ids.is_empty() or rng.randf() * 100.0 >= Data.spores.rare_percent[who] * (1.0 + rules.get("more_rares", 0.0) / 100.0):
		return ""
	return with_trait(rng, Data.make_item(ids[rng.randi() % ids.size()], rng.rand_weighted(quality_weights(depth, rules.luck)) + 1), rules)


## A Prime ingredient from a dungeon that grew from a Spore can have a trait, more often the harder
## it is. Which one depends on its modifiers.
static func with_trait(rng: RandomNumberGenerator, item: String, rules: Dictionary, is_sure: bool = false) -> String:
	if Data.quality_of(item) != 3 or not (is_sure or rng.randf() * 100.0 < Data.traits.percent[int(rules.get("level", 0))] * (1.0 + rules.get("traits", 0.0) / 100.0)):
		return item
	var ids := traits_from(rules.get("mods", []))
	return Data.make_item(item.get_slice(":", 0), 3, ids[rng.randi() % ids.size()])


## Those of its modifiers. One without a trait of its own can bring any of them.
static func traits_from(mods: Array) -> Array[String]:
	var ids: Array[String] = []
	for mod: String in mods:
		if Data.traits.mods.has(mod):
			ids.append(Data.traits.mods[mod])
	if ids.is_empty() or ids.size() < mods.size():
		for id: String in Data.traits.traits:
			if id not in ids:
				ids.append(id)
	return ids


## Enemies that came back only drop something now and then, so clearing rooms again is no way to get rich.
static func roll_refilled(rng: RandomNumberGenerator, depth: int, own: String, elite: bool) -> Array[String]:
	if rng.randf() * 100.0 >= Data.balance.floor.refilled_drop_percent:
		return []
	return roll(rng, depth, own, elite).slice(0, 1)


## A secondary other than the one in hand, or "" most of the time. Favours ones you don't own yet.
static func roll_weapon(rng: RandomNumberGenerator, elite: bool, held: String, unlocked: Array[String], times: float = 1.0) -> String:
	var drops: Dictionary = Data.balance.drops
	if rng.randf() * 100.0 >= (drops.elite_weapon_percent if elite else drops.weapon_percent) * times:
		return ""
	var ids: Array[String] = []
	var weights := PackedFloat32Array()
	for id: String in Data.weapons:
		if Data.is_secondary(id) and id != held:
			ids.append(id)
			weights.append(1.0 if id in unlocked else drops.new_weapon_weight)
	return ids[rng.rand_weighted(weights)]


## Slides from the shallow odds to the deep ones, and with luck on towards the best.
static func quality_weights(depth: int, luck: float = 0.0) -> PackedFloat32Array:
	var drops: Dictionary = Data.balance.drops
	var share := clampf((depth - 1.0) / (drops.deep_at - 1.0), 0.0, 1.0)
	var weights := PackedFloat32Array()
	for i in 3:
		weights.append(lerpf(lerpf(drops.shallow_quality[i], drops.deep_quality[i], share), drops.best_quality[i], minf(luck / drops.best_at_luck, 1.0)))
	return weights
