extends RefCounted
## The rooms of one floor and how they connect. No scene code in here.
## Rooms sit on a grid. Two rooms next to each other always share a door.

const Data := preload("res://scripts/core/data.gd")
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

enum Kind { KITCHEN, PRACTICE, START, FIGHT, EXIT }


class RoomInfo:
	var kind: Kind
	var layout: String  # a scene in scenes/rooms
	var depth := 0  # rooms from the start
	var elite := false  # tougher group, better drops
	var doors: Array[Vector2i] = []
	var cleared := true
	var visited := false
	var drops: Array[Dictionary] = []  # what was left on the floor: {"item", "position"}

	func _init(what: Kind, scene: String) -> void:
		kind = what
		layout = scene


var rooms: Dictionary[Vector2i, RoomInfo] = {}


## The kitchen, with practice to the left and the dungeon through the top door.
static func kitchen() -> RefCounted:
	var plan := new()
	plan.rooms[Vector2i.ZERO] = RoomInfo.new(Kind.PRACTICE, "practice")
	plan.rooms[Vector2i.RIGHT] = RoomInfo.new(Kind.KITCHEN, "kitchen")
	plan.rooms[Vector2i.ZERO].doors.assign([Vector2i.RIGHT])
	plan.rooms[Vector2i.RIGHT].doors.assign([Vector2i.LEFT, Vector2i.UP])
	return plan


## Grows a branching floor out from the start, trying again until it has enough rooms and exits.
static func dungeon(rng: RandomNumberGenerator) -> RefCounted:
	while true:
		var plan := new()
		plan._grow(rng)
		if plan.rooms.size() == int(Data.balance.floor.rooms) and plan._place_exits(rng):
			plan._pick_layouts(rng)
			return plan
	return null


func _grow(rng: RandomNumberGenerator) -> void:
	rooms[Vector2i.ZERO] = RoomInfo.new(Kind.START, "open")
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for side in SIDES:
			var next := cell + side
			# A new room may only touch the one it grew from, which keeps branches apart.
			if rooms.size() >= int(Data.balance.floor.rooms) or rooms.has(next) or _neighbours(next) > 1 or rng.randf() < 0.5:
				continue
			var room := RoomInfo.new(Kind.FIGHT, "")
			room.depth = rooms[cell].depth + 1
			room.cleared = false
			room.doors.append(-side)
			rooms[cell].doors.append(side)
			rooms[next] = room
			queue.append(next)


func _neighbours(cell: Vector2i) -> int:
	return SIDES.filter(func(side: Vector2i) -> bool: return rooms.has(cell + side)).size()


## Picks dead ends at random that are all at least exits_apart rooms from each other,
## in a way that also leaves the elite rooms a place.
func _place_exits(rng: RandomNumberGenerator) -> bool:
	var rules: Dictionary = Data.balance.floor
	var ends: Array[Vector2i] = []
	for cell in rooms:
		if rooms[cell].doors.size() == 1 and rooms[cell].depth >= int(rules.exit_min_depth):
			ends.insert(rng.randi_range(0, ends.size()), cell)
	for first in ends:
		var picked: Array[Vector2i] = [first]
		for cell in ends:
			if picked.size() < int(rules.exits) and picked.all(func(other: Vector2i) -> bool: return rooms_between(cell, other) >= int(rules.exits_apart)):
				picked.append(cell)
		if picked.size() == int(rules.exits) and _place_elites(picked, rng):
			for cell in picked:
				rooms[cell].kind = Kind.EXIT
			return true
	return false


## The nearest way out gets an elite room right in front of it. The others are a longer walk,
## but can be reached without meeting any elites. Further elite rooms are optional detours.
func _place_elites(exits: Array[Vector2i], rng: RandomNumberGenerator) -> bool:
	var by_depth := exits.duplicate()
	by_depth.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return rooms[a].depth < rooms[b].depth)
	if by_depth.size() > 1 and rooms[by_depth[0]].depth == rooms[by_depth[1]].depth:
		return false
	var guard: Vector2i = by_depth[0] + rooms[by_depth[0]].doors[0]
	var safe: Array[Vector2i] = []
	for cell: Vector2i in by_depth.slice(1):
		safe.append_array(way_to(cell))
	if guard in safe:
		return false
	var elites: Array[Vector2i] = [guard]
	var taken := safe + way_to(by_depth[0])
	var others: Array[Vector2i] = []
	for cell in rooms:
		if rooms[cell].depth >= int(Data.balance.floor.elite_min_depth) and cell not in taken:
			others.insert(rng.randi_range(0, others.size()), cell)
	elites.append_array(others.slice(0, int(Data.balance.floor.elites) - 1))
	if elites.size() < int(Data.balance.floor.elites):
		return false
	for cell in elites:
		rooms[cell].elite = true
	return true


## The rooms from the start to this one, both included.
func way_to(cell: Vector2i) -> Array[Vector2i]:
	var way: Array[Vector2i] = [cell]
	while rooms[way[0]].depth > 0:
		for side in rooms[way[0]].doors:
			if rooms[way[0] + side].depth < rooms[way[0]].depth:
				way.push_front(way[0] + side)
				break
	return way


## How many rooms you walk to get from one to the other, through doors.
func rooms_between(from: Vector2i, to: Vector2i) -> int:
	var steps: Dictionary[Vector2i, int] = {from: 0}
	var queue: Array[Vector2i] = [from]
	for cell in queue:
		if cell == to:
			break
		for side in rooms[cell].doors:
			if not steps.has(cell + side):
				steps[cell + side] = steps[cell] + 1
				queue.append(cell + side)
	return steps.get(to, -1)


## Uses every layout once before repeating any.
func _pick_layouts(rng: RandomNumberGenerator) -> void:
	var left: Array = []
	for room: RoomInfo in rooms.values():
		if room.layout == "":
			if left.is_empty():
				left = Data.balance.floor.layouts.duplicate()
			room.layout = left.pop_at(rng.randi() % left.size())
