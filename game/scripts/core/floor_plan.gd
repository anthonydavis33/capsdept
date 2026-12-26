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
		if plan.rooms.size() == int(Data.balance.floor.rooms) and plan._place_exits():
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


## TEMPORARY RULE, until the owner decides which rooms you can extract from:
## the nearest and the farthest dead end, neither right next to the start.
func _place_exits() -> bool:
	var ends: Array[RoomInfo] = []
	for room: RoomInfo in rooms.values():
		if room.doors.size() == 1 and room.depth >= int(Data.balance.floor.exit_min_depth):
			ends.append(room)
	ends.sort_custom(func(a: RoomInfo, b: RoomInfo) -> bool: return a.depth < b.depth)
	if ends.size() < 2 or ends[0].depth == ends[-1].depth:
		return false
	ends[0].kind = Kind.EXIT
	ends[-1].kind = Kind.EXIT
	return true


## Uses every layout once before repeating any.
func _pick_layouts(rng: RandomNumberGenerator) -> void:
	var left: Array = []
	for room: RoomInfo in rooms.values():
		if room.layout == "":
			if left.is_empty():
				left = Data.balance.floor.layouts.duplicate()
			room.layout = left.pop_at(rng.randi() % left.size())
