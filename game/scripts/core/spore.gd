extends RefCounted
## Spores decide what the Mycelium grows next. One is a Dictionary {"level": 3, "mods": ["twin"]}, so
## it can be saved as it is. How many modifiers it has is its quality: Table 1, Choice 2, Prime 3.
## Everything in spores.json. {} is no Spore, which grows the regular dungeon.

const Data := preload("res://scripts/core/data.gd")
const HIDDEN := "???"


static func make(rng: RandomNumberGenerator, level: int, quality: int = 0) -> Dictionary:
	if quality == 0:
		quality = rng.rand_weighted(PackedFloat32Array(Data.spores.quality)) + 1
	var left: Array = Data.spores.mods.keys()
	var mods: Array = []
	for i in quality:
		mods.append(left.pop_at(rng.randi() % left.size()))
	return {"level": clampi(level, 1, int(Data.spores.highest)), "mods": mods}


## What you get for beating the Critic the first time.
static func first() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return make(rng, 1, 1)


## A usable copy of what a save holds, or {} if it makes no sense.
static func restored(from: Variant) -> Dictionary:
	if not from is Dictionary or not from.get("mods") is Array:
		return {}
	var level := int(from.get("level", 0))
	var mods: Array = []
	for id: Variant in from.mods:
		if Data.spores.mods.has(id) and id not in mods:
			mods.append(id)
	if level < 1 or level > int(Data.spores.highest) or mods.is_empty() or mods.size() > 3:
		return {}
	return {"level": level, "mods": mods}


static func title(spore: Dictionary) -> String:
	return "Level %d %sSpore" % [spore.level, Data.QUALITY_PREFIX[spore.mods.size()]]


## The last modifier of a Prime one stays a secret until you go in.
static func has_secret(spore: Dictionary) -> bool:
	return spore.mods.size() == 3


static func known_mods(spore: Dictionary) -> Array:
	return spore.mods.slice(0, 2)


static func mod_names(spore: Dictionary, revealed: bool = false) -> String:
	var names: Array = (spore.mods if revealed else known_mods(spore)).map(func(id: String) -> String: return Data.spores.mods[id].name)
	if has_secret(spore) and not revealed:
		names.append(HIDDEN)
	return ", ".join(names)


static func level_text(level: int) -> String:
	var rules: Dictionary = Data.spores.levels[level]
	var lines: Array[String] = ["Enemies have %d%% more health" % roundi((rules.health - 1.0) * 100.0) + (" and hit %d%% harder." % roundi((rules.damage - 1.0) * 100.0) if rules.damage > 1.0 else ".")]
	lines.append("More and better drops than level %d." % (level - 1) if level > 1 else "More and better drops than usual.")
	if rules.elites > 0:
		lines.append("One more elite room, and more rooms fill up again.")
	if level >= int(Data.spores.rare_from):
		lines.append("Rare ingredients, found nowhere else.")
	return "\n".join(lines)


## The level of the Spore a miniboss leaves behind. Beating all of them always gets you further.
static func next_level(rng: RandomNumberGenerator, level: int, beat_all: bool) -> int:
	var higher: bool = level < 1 or beat_all or rng.randf() * 100.0 < Data.spores.higher_percent
	return mini(level + int(higher), int(Data.spores.highest))


## What a dungeon grown from it is like, all in one place: the level, then its modifiers on top.
static func rules(spore: Dictionary) -> Dictionary:
	var level := int(spore.get("level", 0))
	var base: Dictionary = Data.spores.levels[level]
	var sum := {
		"level": level, "mods": spore.get("mods", []), "health": base.health, "damage": base.damage, "luck": base.luck, "extra": base.extra,
		"elites": Data.balance.floor.elites + base.elites, "refills": Data.balance.floor.refills + base.refills, "refills_deep": Data.balance.floor.refills_deep,
		"quick": 1.0, "enemies": 0, "weapons": 1.0, "elite_spores": Data.spores.elite_percent,
		"favored": "",  # the biome that Overgrown picked
	}
	for id: String in sum.mods:
		var mod: Dictionary = Data.spores.mods[id]
		for key: String in mod.get("times", {}):
			sum[key] *= mod.times[key]
		for key: String in mod.get("adds", {}):
			sum[key] += mod.adds[key]
	return sum
