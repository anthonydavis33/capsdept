extends RefCounted
## What an enemy drops: any ingredient, with quality picked by weight.

const Data := preload("res://scripts/core/data.gd")


static func roll(rng: RandomNumberGenerator) -> Array[String]:
	var drops: Dictionary = Data.balance.enemy.drops
	var ids: Array = Data.ingredients.keys()
	var items: Array[String] = []
	for i in rng.randi_range(int(drops.min), int(drops.max)):
		var quality := rng.rand_weighted(PackedFloat32Array(drops.quality_weights)) + 1
		items.append(Data.make_item(ids[rng.randi() % ids.size()], quality))
	return items
