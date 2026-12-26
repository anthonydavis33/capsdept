extends RefCounted
## What an enemy drops: always its own ingredient, sometimes more from its biome's pantry, with
## better quality the deeper the room. Now and then a secondary weapon.

const Data := preload("res://scripts/core/data.gd")


static func roll(rng: RandomNumberGenerator, depth: int, own: String, elite: bool = false, biome: String = "") -> Array[String]:
	var drops: Dictionary = Data.balance.drops
	var pantry := Data.pantry()
	if biome != "":
		pantry.assign(Data.biomes[biome].pantry)
	var items: Array[String] = []
	var amount := rng.randi_range(int(drops.min), int(drops.max))
	if elite:
		amount += int(Data.balance.floor.elite_extra_drops)
		depth += int(Data.balance.floor.elite_drop_depth)
	for i in amount:
		var quality := rng.rand_weighted(quality_weights(depth)) + 1
		items.append(Data.make_item(own if i == 0 else pantry[rng.randi() % pantry.size()], quality))
	return items


## Enemies that came back only drop something now and then, so clearing rooms again is no way to get rich.
static func roll_refilled(rng: RandomNumberGenerator, depth: int, own: String, elite: bool) -> Array[String]:
	if rng.randf() * 100.0 >= Data.balance.floor.refilled_drop_percent:
		return []
	return roll(rng, depth, own, elite).slice(0, 1)


## A secondary other than the one in hand, or "" most of the time. Favours ones you don't own yet.
static func roll_weapon(rng: RandomNumberGenerator, elite: bool, held: String, unlocked: Array[String]) -> String:
	var drops: Dictionary = Data.balance.drops
	if rng.randf() * 100.0 >= (drops.elite_weapon_percent if elite else drops.weapon_percent):
		return ""
	var ids: Array[String] = []
	var weights := PackedFloat32Array()
	for id: String in Data.weapons:
		if Data.is_secondary(id) and id != held:
			ids.append(id)
			weights.append(1.0 if id in unlocked else drops.new_weapon_weight)
	return ids[rng.rand_weighted(weights)]


## Slides from the shallow odds to the deep ones.
static func quality_weights(depth: int) -> PackedFloat32Array:
	var drops: Dictionary = Data.balance.drops
	var share := clampf((depth - 1.0) / (drops.deep_at - 1.0), 0.0, 1.0)
	var weights := PackedFloat32Array()
	for i in 3:
		weights.append(lerpf(drops.shallow_quality[i], drops.deep_quality[i], share))
	return weights
