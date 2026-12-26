extends RefCounted
## The kitchen, the practice room and the dungeon that grows out of the kitchen, and how they
## connect. No scene code in here. Rooms sit on a grid. Two next to each other always share a door.

const Data := preload("res://scripts/core/data.gd")
const Stew := preload("res://scripts/core/stew.gd")
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

enum Kind { KITCHEN, PRACTICE, FIGHT, SAFE, MINIBOSS, BOSS }

const HOME := Vector2i.ZERO  # the kitchen
const PRACTICE_CELL := Vector2i.RIGHT
const BOSS_CELL := Vector2i.UP  # only there during a fight, see add_boss
const ENTRANCE := Vector2i.LEFT  # the first room of the dungeon


class RoomInfo:
	var kind: Kind
	var biome := ""  # see biomes.json. A secret until you've been there.
	var layout: String  # a scene in scenes/rooms
	var depth := 0  # rooms from the kitchen
	var elite := false  # tougher group, better drops
	var doors: Array[Vector2i] = []
	var cleared := true
	var visited := false
	var refilled := false  # enemies came back, and they drop less
	var stew: Stew  # safe rooms only
	var drops: Array[Dictionary] = []  # what was left on the floor: {"item", "position"}

	## Behind a door with a skull.
	func is_dangerous() -> bool:
		return elite or kind in [Kind.MINIBOSS, Kind.BOSS]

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


## Those two with a new dungeon, trying again until everything has a place.
static func with_dungeon(rng: RandomNumberGenerator) -> RefCounted:
	while true:
		var plan := kitchen()
		plan._grow(rng)
		if plan.dungeon_cells().size() == int(Data.balance.floor.rooms) and plan._scatter_biomes(rng) and plan._place_ends(rng) and plan._place_elites(rng):
			plan._pick_layouts(rng)
			return plan
	return null


## The dining room behind the big door. No doors: you win or you don't.
func add_boss() -> void:
	rooms[BOSS_CELL] = RoomInfo.new(Kind.BOSS, "dining")
	rooms[BOSS_CELL].cleared = false


func dungeon_cells() -> Array[Vector2i]:
	return rooms.keys().filter(func(cell: Vector2i) -> bool: return rooms[cell].kind in [Kind.FIGHT, Kind.SAFE, Kind.MINIBOSS])


func biome_cells(biome: String) -> Array[Vector2i]:
	return dungeon_cells().filter(func(cell: Vector2i) -> bool: return rooms[cell].biome == biome)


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


## Each biome starts in a random room and spreads through the doors until every room has one, so
## each is one cluster, of any shape, anywhere.
func _scatter_biomes(rng: RandomNumberGenerator) -> bool:
	var left := dungeon_cells()
	for biome: String in Data.biomes:
		rooms[left.pop_at(rng.randi() % left.size())].biome = biome
	while not left.is_empty():
		var cell: Vector2i = left[rng.randi() % left.size()]
		var side: Vector2i = rooms[cell].doors[rng.randi() % rooms[cell].doors.size()]
		if rooms[cell + side].biome != "":
			rooms[cell].biome = rooms[cell + side].biome
			left.erase(cell)
	return Data.biomes.keys().all(func(biome: String) -> bool: return biome_cells(biome).size() >= int(Data.balance.floor.biome_min_rooms))


## Every biome has its miniboss at its farthest dead end and a safe room at another one. Safe rooms
## are at least safe_rooms_apart rooms from each other.
func _place_ends(rng: RandomNumberGenerator) -> bool:
	var rules: Dictionary = Data.balance.floor
	var safe: Array[Vector2i] = []
	for biome: String in Data.biomes:
		var ends: Array[Vector2i] = []
		for cell in biome_cells(biome):
			if rooms[cell].doors.size() == 1 and rooms[cell].depth >= int(rules.safe_room_min_depth):
				ends.insert(rng.randi_range(0, ends.size()), cell)
		if ends.size() < 2:
			return false
		var lair := ends[0]
		for cell in ends:
			if rooms[cell].depth > rooms[lair].depth:
				lair = cell
		ends.erase(lair)
		ends = ends.filter(func(cell: Vector2i) -> bool:
			return safe.all(func(other: Vector2i) -> bool: return rooms_between(cell, other) >= int(rules.safe_rooms_apart)))
		if ends.is_empty():
			return false
		safe.append(ends[0])
		rooms[lair].kind = Kind.MINIBOSS
		rooms[lair].layout = "open"
		rooms[ends[0]].kind = Kind.SAFE
		rooms[ends[0]].layout = "safe"
		rooms[ends[0]].cleared = true
		rooms[ends[0]].stew = Stew.new()
	return true


## The nearest safe room gets an elite room right in front of it. The others are at least as long a
## walk, but can be reached without meeting any elites. Further elite rooms are optional detours.
func _place_elites(rng: RandomNumberGenerator) -> bool:
	var rules: Dictionary = Data.balance.floor
	var safe: Array[Vector2i] = []
	for cell in rooms:
		if rooms[cell].kind == Kind.SAFE:
			safe.insert(rng.randi_range(0, safe.size()), cell)
	var nearest := safe[0]
	for cell in safe:
		if rooms[cell].depth < rooms[nearest].depth:
			nearest = cell
	var taken := way_to(nearest)
	var guard := taken[-2]
	for cell in safe:
		if cell != nearest:
			if guard in way_to(cell):
				return false
			taken.append_array(way_to(cell))
	var others: Array[Vector2i] = []
	for cell in dungeon_cells():
		if rooms[cell].kind == Kind.FIGHT and rooms[cell].depth >= int(rules.elite_min_depth) and cell not in taken:
			others.insert(rng.randi_range(0, others.size()), cell)
	if others.size() < int(rules.elites) - 1:
		return false
	rooms[guard].elite = true
	for cell: Vector2i in others.slice(0, int(rules.elites) - 1):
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
