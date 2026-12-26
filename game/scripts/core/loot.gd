extends RefCounted
## What an enemy drops: any ingredient, with better quality the deeper the room.

const Data := preload("res://scripts/core/data.gd")


static func roll(rng: RandomNumberGenerator, depth: int, elite: bool = false) -> Array[String]:
	var drops: Dictionary = Data.balance.drops
	var ids: Array = Data.ingredients.keys()
	var items: Array[String] = []
	var amount := rng.randi_range(int(drops.min), int(drops.max))
	if elite:
		amount += int(Data.balance.floor.elite_extra_drops)
		depth += int(Data.balance.floor.elite_drop_depth)
	for i in amount:
		var quality := rng.rand_weighted(quality_weights(depth)) + 1
		items.append(Data.make_item(ids[rng.randi() % ids.size()], quality))
	return items


## Slides from the shallow odds to the deep ones.
static func quality_weights(depth: int) -> PackedFloat32Array:
	var drops: Dictionary = Data.balance.drops
	var share := clampf((depth - 1.0) / (drops.deep_at - 1.0), 0.0, 1.0)
	var weights := PackedFloat32Array()
	for i in 3:
		weights.append(lerpf(drops.shallow_quality[i], drops.deep_quality[i], share))
	return weights
