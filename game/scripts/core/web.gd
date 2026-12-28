extends RefCounted
## The web of passives in passives.json, which all chefs share. Each starts in their own corner and
## can grow anywhere from there. A path is an Array of ids, and every one in it is connected to the start.
##
## A corner has seven: 0 is the first, 1 and 2 follow, then 3 (towards the corner before) and 4
## (towards the next one), and both lead to 5 and 6. A bridge has three between two corners. Each in
## the middle is behind a corner and opposite the bridge that also leads to it, so all three are six steps from everyone.

const Data := preload("res://scripts/core/data.gd")
const INSIDE := [[0, 1], [0, 2], [1, 3], [2, 4], [3, 5], [4, 5], [5, 6]]

static var links: Dictionary = _all_links()


static func _all_links() -> Dictionary:
	var all := {}
	var web := Data.passives
	for id: String in web.passives:
		all[id] = [] as Array[String]
	var corners: Array = web.corners.keys()
	for i in corners.size():
		var ids: Array = web.corners[corners[i]]
		for pair: Array in INSIDE:
			_link(all, ids[pair[0]], ids[pair[1]])
		var bridge: Array = web.bridges[i]
		_link(all, ids[4], bridge[0])
		_link(all, bridge[0], bridge[1])
		_link(all, bridge[1], bridge[2])
		_link(all, bridge[2], web.corners[corners[(i + 1) % corners.size()]][3])
		var middle: String = web.middle[corners[i]]
		_link(all, ids[6], middle)
		_link(all, web.bridges[(i + 1) % corners.size()][1], middle)
	return all


static func _link(all: Dictionary, one: String, other: String) -> void:
	all[one].append(other)
	all[other].append(one)


static func start_of(chef: String) -> String:
	return Data.passives.corners[chef][0]


static func is_next(path: Array, chef: String, id: String) -> bool:
	return id == start_of(chef) or links[id].any(func(other: String) -> bool: return other in path)


## Whether every one of them still hangs on the start.
static func is_whole(path: Array, chef: String) -> bool:
	if path.is_empty():
		return true
	if start_of(chef) not in path:
		return false
	var reached: Array = [start_of(chef)]
	for id: String in reached:  # grows along the way
		for next: String in links[id]:
			if next in path and next not in reached:
				reached.append(next)
	return reached.size() == path.size()


## What is left of a saved path, if the web or the points have changed since.
static func restored(from: Variant, chef: String, points: int) -> Array[String]:
	var path: Array[String] = []
	if not from is Array:
		return path
	var grew := true
	while grew and path.size() < points:
		grew = false
		for id: Variant in from:
			if id is String and links.has(id) and id not in path and path.size() < points and is_next(path, chef, id):
				path.append(id)
				grew = true
	return path


static func passive(id: String) -> Dictionary:
	return Data.passives.passives[id]


## How many passives that much growth is worth.
static func points(growth: int) -> int:
	var count := 0
	for step: int in Data.passives.growth.steps:
		growth -= step
		if growth < 0:
			break
		count += 1
	return count


static func most_points() -> int:
	return Data.passives.growth.steps.size()


## How far it is to the next one: [have, need], or [] once you have them all.
static func progress(growth: int) -> Array[int]:
	for step: int in Data.passives.growth.steps:
		if growth < step:
			return [growth, step]
		growth -= step
	return []
