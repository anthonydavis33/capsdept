extends RefCounted
## Which enemies a room gets. Each kind has a weight, the depth it starts at and a limit per room
## in balance.json. Few kinds at once, so a fight stays readable.

const Data := preload("res://scripts/core/data.gd")


## Kinds that rooms can start with, in one biome or anywhere. Others, like peas, only come from
## another enemy, and minibosses have a room of their own.
static func kinds(biome: String = "") -> Array[String]:
	var found: Array[String] = []
	for kind: String in Data.balance.enemies:
		if Data.balance.enemies[kind].has("weight") and (biome == "" or kind in Data.biomes[biome].enemies):
			found.append(kind)
	return found


static func minibosses() -> Array[String]:
	var found: Array[String] = []
	for biome: String in Data.biomes:
		found.append(Data.biomes[biome].miniboss)
	return found


static func pick(rng: RandomNumberGenerator, amount: int, depth: int, biome: String = "") -> Array[String]:
	var group: Array[String] = []
	var used := {}
	for i in amount:
		var choices: Array[String] = []
		var weights := PackedFloat32Array()
		for kind in kinds(biome):
			var rules: Dictionary = Data.balance.enemies[kind]
			var fits: bool = depth >= rules.from_depth and used.get(kind, 0) < rules.get("most", amount)
			if fits and (used.has(kind) or used.size() < Data.balance.floor.most_kinds):
				choices.append(kind)
				weights.append(rules.weight)
		if choices.is_empty():
			return pick(rng, amount, depth, biome)  # every kind in it is at its limit, so start over
		var kind := choices[rng.rand_weighted(weights)]
		used[kind] = used.get(kind, 0) + 1
		group.append(kind)
	return group
