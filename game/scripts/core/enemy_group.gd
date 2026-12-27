extends RefCounted
## Which enemies a room gets. Each kind has a weight, the depth it starts at and a limit per room
## in balance.json. Few kinds at once, so a fight stays readable.

const Data := preload("res://scripts/core/data.gd")
const TRIES := 12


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
	for i in TRIES:
		var group := _pick(rng, amount, depth, biome, 0)
		if not group.is_empty():
			return group
	return _pick(rng, amount, depth, biome, amount)


## Empty if every kind in it is at its limit. A group too big for its biome may bend the limits up
## to `spare` times: first another kind, then more of each.
static func _pick(rng: RandomNumberGenerator, amount: int, depth: int, biome: String, most_spare: int) -> Array[String]:
	var group: Array[String] = []
	var used := {}
	for i in amount:
		var choices: Array[String] = []
		var weights := PackedFloat32Array()
		var spare := 0
		while choices.is_empty():
			for kind in kinds(biome):
				var rules: Dictionary = Data.balance.enemies[kind]
				var fits: bool = depth >= rules.from_depth and used.get(kind, 0) < rules.get("most", amount) + maxi(spare - 2, 0)
				if fits and (used.has(kind) or used.size() < Data.balance.floor.most_kinds + spare):
					choices.append(kind)
					weights.append(rules.weight)
			spare += 1
			if choices.is_empty() and spare > most_spare:
				return []
		var kind := choices[rng.rand_weighted(weights)]
		used[kind] = used.get(kind, 0) + 1
		group.append(kind)
	return group
