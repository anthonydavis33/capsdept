extends RefCounted
## The kitchen, the practice room and the dungeon that grows out of the kitchen, and how they
## connect. No scene code in here. Rooms sit on a grid. Two next to each other always share a door.

const Data := preload("res://scripts/core/data.gd")
const Stew := preload("res://scripts/core/stew.gd")
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

enum Kind { KITCHEN, PRACTICE, FIGHT, SAFE }

const HOME := Vector2i.ZERO  # the kitchen
const PRACTICE_CELL := Vector2i.RIGHT
const BOSS_CELL := Vector2i.UP  # kept free
const ENTRANCE := Vector2i.LEFT  # the first room of the dungeon


class RoomInfo:
	var kind: Kind
	var layout: String  # a scene in scenes/rooms
	var depth := 0  # rooms from the kitchen
	var elite := false  # tougher group, better drops
	var doors: Array[Vector2i] = []
	var cleared := true
	var visited := false
	var refilled := false  # enemies came back, and they drop less
	var stew: Stew  # safe rooms only
	var drops: Array[Dictionary] = []  # what was left on the floor: {"item", "position"}

	func _init(what: Kind, scene: String) -> void:
		kind = what
		layout = scene


var rooms: Dictionary[Vector2i, RoomInfo] = {}


## The two rooms that never change.
static func kitchen() -> RefCounted:
	var plan := new()
	plan.rooms[HOME] = RoomInfo.new(Kind.KITCHEN, "kitchen")
	plan.rooms[PRACTICE_CELL] = RoomInfo.new(Kind.PRACTICE, "practice")
	plan.rooms[HOME].doors.assign([PRACTICE_CELL])
	plan.rooms[PRACTICE_CELL].doors.assign([-PRACTICE_CELL])
	return plan


## Those two with a new dungeon, trying again until it has enough rooms and safe rooms.
static func with_dungeon(rng: RandomNumberGenerator) -> RefCounted:
	while true:
		var plan := kitchen()
		plan._grow(rng)
		if plan.dungeon_cells().size() == int(Data.balance.floor.rooms) and plan._place_safe_rooms(rng):
			plan._pick_layouts(rng)
			return plan
	return null


func dungeon_cells() -> Array[Vector2i]:
	return rooms.keys().filter(func(cell: Vector2i) -> bool: return rooms[cell].kind in [Kind.FIGHT, Kind.SAFE])


## Branches out from the entrance, always to the left of the kitchen.
func _grow(rng: RandomNumberGenerator) -> void:
	_add_fight(HOME, ENTRANCE)
	var queue: Array[Vector2i] = [ENTRANCE]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for side in SIDES:
			var next := cell + side
			# A new room may only touch the one it grew from, which keeps branches apart.
			var fits := next.x < HOME.x and not rooms.has(next) and _neighbours(next) == 1
			if fits and dungeon_cells().size() < int(Data.balance.floor.rooms) and rng.randf() < 0.5:
				_add_fight(cell, side)
				queue.append(next)


func _add_fight(from: Vector2i, side: Vector2i) -> void:
	var room := RoomInfo.new(Kind.FIGHT, "")
	room.depth = rooms[from].depth + 1
	room.cleared = false
	room.doors.append(-side)
	rooms[from].doors.append(side)
	rooms[from + side] = room


## Opening a new room wakes up some you already cleared, but never the one you just left, so the
## way back is dangerous. Returns which.
func refill(rng: RandomNumberGenerator, opened: Vector2i, came_from: Vector2i) -> Array[Vector2i]:
	var rules: Dictionary = Data.balance.floor
	var choices: Array[Vector2i] = []
	for cell in dungeon_cells():
		if rooms[cell].kind == Kind.FIGHT and rooms[cell].visited and rooms[cell].cleared and cell not in [opened, came_from]:
			choices.insert(rng.randi_range(0, choices.size()), cell)
	var picked := choices.slice(0, int(rules.refills_deep if rooms[opened].depth >= rules.refills_deep_from else rules.refills))
	for cell in picked:
		rooms[cell].cleared = false
		rooms[cell].refilled = true
	return picked


func _neighbours(cell: Vector2i) -> int:
	return SIDES.filter(func(side: Vector2i) -> bool: return rooms.has(cell + side) or cell + side == BOSS_CELL).size()


## Picks dead ends at random that are all at least safe_rooms_apart rooms from each other,
## in a way that also leaves the elite rooms a place.
func _place_safe_rooms(rng: RandomNumberGenerator) -> bool:
	var rules: Dictionary = Data.balance.floor
	var ends: Array[Vector2i] = []
	for cell in rooms:
		if rooms[cell].doors.size() == 1 and rooms[cell].depth >= int(rules.safe_room_min_depth):
			ends.insert(rng.randi_range(0, ends.size()), cell)
	for first in ends:
		var picked: Array[Vector2i] = [first]
		for cell in ends:
			if picked.size() < int(rules.safe_rooms) and picked.all(func(other: Vector2i) -> bool: return rooms_between(cell, other) >= int(rules.safe_rooms_apart)):
				picked.append(cell)
		if picked.size() == int(rules.safe_rooms) and _place_elites(picked, rng):
			for cell in picked:
				rooms[cell].kind = Kind.SAFE
				rooms[cell].layout = "safe"
				rooms[cell].cleared = true
				rooms[cell].stew = Stew.new()
			return true
	return false


## The nearest safe room gets an elite room right in front of it. The others are a longer walk,
## but can be reached without meeting any elites. Further elite rooms are optional detours.
func _place_elites(ends: Array[Vector2i], rng: RandomNumberGenerator) -> bool:
	var by_depth := ends.duplicate()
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


## The rooms from the kitchen to this one, both included.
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
