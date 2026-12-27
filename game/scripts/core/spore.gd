extends RefCounted
## Spores decide what the Mycelium grows next. One is a Dictionary {"level": 3, "mods": ["twin"]}, so
## it can be saved as it is. How many modifiers it has is its quality: Table 1, Choice 2, Prime 3.
## Everything in spores.json. {} is no Spore, which grows the regular dungeon.
## A boss Spore also has "boss": true. It changes the Critic instead, with modifiers of his own.

const Data := preload("res://scripts/core/data.gd")
const HIDDEN := "???"


static func make(rng: RandomNumberGenerator, level: int, quality: int = 0, boss: bool = false) -> Dictionary:
	level = clampi(level, 1, int(Data.spores.highest))
	if quality == 0:
		quality = rng.rand_weighted(PackedFloat32Array(Data.spores.quality)) + 1
	quality = maxi(quality, int(Data.spores.levels[level].least_mods))
	var left: Array = (Data.spores.boss_mods if boss else Data.spores.mods).keys()
	var mods: Array = []
	for i in quality:
		mods.append(left.pop_at(rng.randi() % left.size()))
	return _of(level, mods, boss)


static func _of(level: int, mods: Array, boss: bool) -> Dictionary:
	return {"level": level, "mods": mods, "boss": true} if boss else {"level": level, "mods": mods}


static func is_boss(spore: Dictionary) -> bool:
	return spore.get("boss", false)


## A modifier of either kind. No two have the same id.
static func mod(id: String) -> Dictionary:
	return Data.spores.mods[id] if Data.spores.mods.has(id) else Data.spores.boss_mods[id]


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
	var boss: bool = from.get("boss") is bool and from.boss
	var mods: Array = []
	for id: Variant in from.mods:
		if (Data.spores.boss_mods if boss else Data.spores.mods).has(id) and id not in mods:
			mods.append(id)
	if level < 1 or level > int(Data.spores.highest) or mods.is_empty() or mods.size() > 3:
		return {}
	return _of(level, mods, boss)


static func title(spore: Dictionary) -> String:
	return "Level %d %s%sSpore" % [spore.level, Data.QUALITY_PREFIX[spore.mods.size()], "Boss " if is_boss(spore) else ""]


## The last modifier of a Prime one stays a secret until you go in.
static func has_secret(spore: Dictionary) -> bool:
	return spore.mods.size() == 3


static func known_mods(spore: Dictionary) -> Array:
	return spore.mods.slice(0, 2)


static func mod_names(spore: Dictionary, revealed: bool = false) -> String:
	var names: Array = (spore.mods if revealed else known_mods(spore)).map(func(id: String) -> String: return mod(id).name)
	if has_secret(spore) and not revealed:
		names.append(HIDDEN)
	return ", ".join(names)


## What entering it reveals, or "".
static func secret_text(spore: Dictionary) -> String:
	return "The ??? was %s!" % mod(spore.mods[-1]).name if has_secret(spore) else ""


static func level_text(level: int) -> String:
	var here: Dictionary = Data.spores.levels[level]
	var lines: Array[String] = [_tougher("Enemies have", "hit", here.health, here.damage)]
	lines.append("More and better drops than level %d." % (level - 1) if level > 1 else "More and better drops than usual.")
	if here.elites > 0:
		lines.append("One more elite room, and more rooms fill up again.")
	if here.furious:
		lines.append("Minibosses are furious from the start.")
	if here.elite_mods:
		lines.append("Every elite room has a modifier of its own.")
	if not Data.rare(level).is_empty():
		lines.append("Rare ingredients, found nowhere else." if Data.rare(level).size() < Data.rare().size() else "Every rare ingredient there is.")
	return "\n".join(lines)


static func boss_text(spore: Dictionary) -> String:
	var here := boss_rules(spore)
	var lines: Array[String] = [_tougher("The Critic has", "hits", here.health, here.damage)]
	if here.furious:
		lines.append("He's furious from the start.")
	var leaves := "He leaves %d Prime ingredients" % (Data.balance.boss.drops + int(spore.level) / 2)
	lines.append(leaves + (", %d rare one%s" % [here.rares, "" if here.rares == 1 else "s"] if here.rares > 0 else "") + " and a Spore one level higher." if spore.level < int(Data.spores.highest) else leaves + ", %d rare ones and a Spore." % here.rares)
	return "\n".join(lines)


static func _tougher(who: String, hit: String, health: float, damage: float) -> String:
	return "%s %d%% more health" % [who, roundi((health - 1.0) * 100.0)] + (" and %s %d%% harder." % [hit, roundi((damage - 1.0) * 100.0)] if damage > 1.0 else ".")


## The level of the Spore a miniboss leaves behind. Beating all of them always gets you further,
## but not past what is open, see RunState.deepest.
static func next_level(rng: RandomNumberGenerator, level: int, beat_all: bool, deepest: int) -> int:
	var higher: bool = level < 1 or beat_all or rng.randf() * 100.0 < Data.spores.higher_percent
	return mini(level + int(higher), maxi(level, deepest))


## What a dungeon grown from it is like, all in one place: the level, then its modifiers on top.
## An elite room may have one more.
static func rules(spore: Dictionary, one_more: String = "") -> Dictionary:
	var level := int(spore.get("level", 0))
	var base: Dictionary = Data.spores.levels[level]
	var sum := {
		"level": level, "mods": spore.get("mods", []).duplicate(), "health": base.health, "damage": base.damage, "luck": base.luck, "extra": base.extra,
		"elites": Data.balance.floor.elites + base.elites, "refills": Data.balance.floor.refills + base.refills, "refills_deep": Data.balance.floor.refills_deep,
		"furious": base.furious, "elite_mods": base.elite_mods,
		"quick": 1.0, "enemies": 0, "weapons": 1.0, "elite_spores": Data.spores.elite_percent,
		"favored": "",  # the biome that Overgrown picked
	}
	if one_more != "":
		sum.mods.append(one_more)
	return _changed(sum)


## The same for the Critic's room. His health grows slower, because he has so much of it.
static func boss_rules(spore: Dictionary) -> Dictionary:
	var level := int(spore.get("level", 0))
	var sum := rules({"level": level})
	sum.mods = spore.get("mods", [])
	sum.health = 1.0 + (sum.health - 1.0) * Data.spores.boss_health_share
	sum.merge({"drops": Data.balance.boss.drops + level / 2, "rares": Data.spores.levels[level].boss_rares, "spores": mini(level, 1), "gifts": 0})
	return _changed(sum)


static func _changed(sum: Dictionary) -> Dictionary:
	for id: String in sum.mods:
		var changes := mod(id)
		for key: String in changes.get("times", {}):
			sum[key] *= changes.times[key]
		for key: String in changes.get("adds", {}):
			sum[key] += changes.adds[key]
	return sum
