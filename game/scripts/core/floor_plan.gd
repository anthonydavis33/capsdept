extends RefCounted
## The kitchen, the practice room and the dungeon that grows out of the kitchen, and how they
## connect. No scene code in here. Rooms sit on a grid. Two next to each other always share a door.

const Data := preload("res://scripts/core/data.gd")
const Stew := preload("res://scripts/core/stew.gd")
const Spore := preload("res://scripts/core/spore.gd")
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

enum Kind { KITCHEN, PRACTICE, FIGHT, SAFE, MINIBOSS, BOSS, PAGE }

const HOME := Vector2i.ZERO  # the kitchen
const PRACTICE_CELL := Vector2i.RIGHT
const BOSS_CELL := Vector2i.UP  # only there during a fight, see add_boss
const SCATTERS := 8  # tries before growing other rooms
const ENTRANCE := Vector2i.LEFT  # the first room of the dungeon


class RoomInfo:
	var kind: Kind
	var biome := ""  # see biomes.json. A secret until you've been there.
	var layout: String  # a scene in scenes/rooms
	var map := ""  # in grown.json, painted over the layout
	var mirrored := false  # that map, left to right
	var depth := 0  # rooms from the kitchen
	var elite := false  # tougher group, better drops
	var mod := ""  # one more modifier, only for this elite room
	var doors: Array[Vector2i] = []
	var cleared := true
	var visited := false
	var refilled := false  # enemies came back, and they drop less
	var stew: Stew  # safe rooms only
	var staged := {}  # what is set up by hand in here, see opening.json
	var own := {}  # a page you wrote, for the Host's room and the end of a course
	var recipe := ""  # whose torn page is guarded in here
	var drops: Array[Dictionary] = []  # what was left on the floor: {"item", "position"}

	## Behind a door with a skull.
	func is_dangerous() -> bool:
		return elite or kind in [Kind.MINIBOSS, Kind.BOSS]

	func _init(what: Kind, scene: String) -> void:
		kind = what
		layout = scene


var rooms: Dictionary[Vector2i, RoomInfo] = {}
var biomes: Array[String] = []  # the ones in this dungeon, out of all there are
var spore := {}  # what it grew from, or {} for the regular dungeon
var rules := Spore.rules({})
var boss_spore := {}  # see add_boss
var is_first_night := false
var course := 0  # of the Long Table, or 0


## Which biomes a dungeon has, those that something pulls towards first.
static func _pick_biomes(rng: RandomNumberGenerator, pulls: Dictionary) -> Array[String]:
	var picked: Array[String] = []
	for biome: String in Data.biomes:
		picked.insert(rng.randi_range(0, picked.size()), biome)
	var wanted := picked.filter(func(biome: String) -> bool: return pulls[biome] > 0)
	var others := picked.filter(func(biome: String) -> bool: return pulls[biome] == 0)
	picked.assign((wanted + others).slice(0, int(Data.balance.floor.biomes)))
	return picked


## The two rooms that never change.
static func kitchen() -> RefCounted:
	var plan := new()
	plan.rooms[HOME] = RoomInfo.new(Kind.KITCHEN, "kitchen")
	plan.rooms[PRACTICE_CELL] = RoomInfo.new(Kind.PRACTICE, "practice")
	plan.rooms[HOME].doors.assign([PRACTICE_CELL])
	plan.rooms[PRACTICE_CELL].doors.assign([-PRACTICE_CELL])
	return plan


## The one dungeon that is always the same, for a new game: a few rooms in a row, each about one thing.
static func first_night() -> RefCounted:
	var plan := new()
	plan.is_first_night = true
	plan.biomes.assign([Data.opening.biome])
	plan.rules.refills = 0
	plan.rules.refills_deep = 0
	plan.rooms[HOME] = RoomInfo.new(Kind.KITCHEN, "kitchen")
	var cell := HOME
	for staged: Dictionary in Data.opening.rooms:
		plan._add_fight(cell, ENTRANCE)
		cell += ENTRANCE
		var room: RoomInfo = plan.rooms[cell]
		room.staged = staged
		room.kind = {"fight": Kind.FIGHT, "safe": Kind.SAFE, "miniboss": Kind.MINIBOSS}[staged.kind]
		room.layout = staged.layout
		room.depth = int(staged.depth)
		room.biome = Data.opening.biome
		room.cleared = room.kind != Kind.MINIBOSS and staged.get("enemies", []).is_empty()
		if room.kind == Kind.SAFE:
			room.map = Data.biomes[room.biome].get("safe_map", "")
	return plan


## One course of the Long Table: a few rooms in a row in one biome, then a safe room, and a page of your
## own at the end. The kitchen isn't there. Every course is a level higher, and it never ends.
static func long_table(rng: RandomNumberGenerator, number: int, page: Dictionary, not_biome: String = "") -> RefCounted:
	var plan := new()
	var highest := int(Data.spores.highest)
	plan.course = number
	while plan.spore.is_empty() or plan.spore.mods.any(func(id: String) -> bool: return id in Data.own_page.table.not):
		plan.spore = Spore.make(rng, mini(number, highest))
	plan.spore.over = maxi(number - highest, 0)
	plan.rules = Spore.rules(plan.spore)
	plan.rules.refills = 0
	plan.rules.refills_deep = 0
	var places: Array = Data.biomes.keys().filter(func(id: String) -> bool: return id != not_biome)
	var biome: String = places[rng.randi() % places.size()]
	plan.biomes.assign([biome])
	if plan.has_mod("overgrown"):
		plan.rules.favored = biome
	var fights := int(Data.own_page.table.fights)
	var cell := ENTRANCE
	for i in fights + 3:
		var room := RoomInfo.new(Kind.FIGHT, "")
		room.biome = biome
		room.depth = int(Data.own_page.table.depth) + i
		room.cleared = false
		if i == fights:
			room.elite = true
		elif i == fights + 1:
			room.kind = Kind.SAFE
			room.layout = "safe"
			room.cleared = true
			room.stew = null if plan.has_mod("famine") else Stew.new()
		elif i == fights + 2:
			room.kind = Kind.PAGE
			room.layout = "open"
			room.own = page
		plan.rooms[cell] = room
		# Down after going left, or left, so the way winds but never touches itself.
		cell += Vector2i.DOWN if i % 2 == 1 and rng.randf() < 0.6 else Vector2i.LEFT
	for one: Vector2i in plan.rooms:
		for side in SIDES:
			if plan.rooms.has(one + side):
				plan.rooms[one].doors.append(side)
	plan._pick_layouts(rng)
	plan._pick_maps(rng)
	plan._give_elites_mods(rng)
	return plan


## The first night has taught what it's there for once you've seen the way out.
func has_found_way_out() -> bool:
	return rooms.values().any(func(room: RoomInfo) -> bool: return room.kind == Kind.SAFE and room.visited)


## Those two with a new dungeon, trying again until everything has a place. Ingredients fed to the
## Mycelium pull it towards the biomes they come from, which are then sure to be there.
static func with_dungeon(rng: RandomNumberGenerator, from_spore: Dictionary = {}, fed: Array[String] = []) -> RefCounted:
	var pulls := {}
	for biome: String in Data.biomes:
		pulls[biome] = 0
	for item in fed:
		pulls[Data.biome_of(item)] += Data.quality_of(item)
	var picked := _pick_biomes(rng, pulls)
	for biome: String in Data.biomes:
		if biome not in picked:
			pulls.erase(biome)
	while true:
		var plan := kitchen()
		plan.biomes = picked
		plan.spore = from_spore
		plan.rules = Spore.rules(from_spore)
		plan._grow(rng)
		if plan.dungeon_cells().size() != int(Data.balance.floor.rooms) or plan._far_ends(plan.dungeon_cells()).size() < 2 * picked.size():
			continue
		for i in SCATTERS:
			if plan._scatter_biomes(rng, pulls.duplicate()) and plan._place_ends(rng) and plan._place_elites(rng):
				plan._pick_layouts(rng)
				plan._pick_maps(rng)
				plan._give_elites_mods(rng)
				return plan
			plan._forget_places()
	return null


## Somewhere off the way to the safe rooms, and it looks like any other room until you're in it. At a
## dead end if possible. Returns false if there is no such room.
func hide_page(rng: RandomNumberGenerator, recipe: String) -> bool:
	var on_way: Array[Vector2i] = [ENTRANCE]
	for cell in dungeon_cells():
		if rooms[cell].kind == Kind.SAFE:
			on_way.append_array(way_to(cell))
	var best: Array[Vector2i] = []
	var best_score := -1
	for cell in dungeon_cells():
		if rooms[cell].kind != Kind.FIGHT or rooms[cell].elite or cell in on_way:
			continue
		var score := int(rooms[cell].depth >= int(Data.balance.floor.elite_min_depth)) * 2 + int(rooms[cell].doors.size() == 1)
		if score > best_score:
			best_score = score
			best.clear()
		if score == best_score:
			best.append(cell)
	if best.is_empty():
		return false
	var place := rooms[best[rng.randi() % best.size()]]
	place.kind = Kind.PAGE
	place.recipe = recipe
	place.layout = "open"
	place.map = ""
	return true


## So the same rooms can be given out again.
func _forget_places() -> void:
	rules.favored = ""
	for cell in dungeon_cells():
		var room := rooms[cell]
		room.kind = Kind.FIGHT
		room.biome = ""
		room.layout = ""
		room.cleared = false
		room.elite = false
		room.stew = null


## The dining room behind the big door. No doors: you win or you don't.
func add_boss(from_spore: Dictionary = {}) -> void:
	boss_spore = from_spore
	rooms[BOSS_CELL] = RoomInfo.new(Kind.BOSS, "dining")
	rooms[BOSS_CELL].cleared = false


func has_mod(id: String) -> bool:
	return id in rules.mods


## In the hardest dungeons every elite room has one, other than those the whole dungeon has.
func _give_elites_mods(rng: RandomNumberGenerator) -> void:
	var left: Array = Data.spores.elite_mods.filter(func(id: String) -> bool: return not has_mod(id))
	if not rules.elite_mods or left.is_empty():
		return
	for cell in dungeon_cells():
		if rooms[cell].elite:
			rooms[cell].mod = left[rng.randi() % left.size()]


func beat_every_miniboss() -> bool:
	return rooms.values().all(func(room: RoomInfo) -> bool: return room.kind != Kind.MINIBOSS or room.cleared)


func dungeon_cells() -> Array[Vector2i]:
	return rooms.keys().filter(func(cell: Vector2i) -> bool: return rooms[cell].kind in [Kind.FIGHT, Kind.SAFE, Kind.MINIBOSS, Kind.PAGE])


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
	var choices: Array[Vector2i] = []
	for cell in dungeon_cells():
		if rooms[cell].kind == Kind.FIGHT and rooms[cell].visited and rooms[cell].cleared and cell not in [opened, came_from]:
			choices.insert(rng.randi_range(0, choices.size()), cell)
	var picked := choices.slice(0, int(maxf(rules.refills, rules.refills_deep) if rooms[opened].depth >= Data.balance.floor.refills_deep_from else rules.refills))
	for cell in picked:
		rooms[cell].cleared = false
		rooms[cell].refilled = true
	return picked


func _neighbours(cell: Vector2i) -> int:
	return SIDES.filter(func(side: Vector2i) -> bool: return rooms.has(cell + side) or cell + side == BOSS_CELL).size()


## Each biome starts in a random room and spreads through the doors until every room has one, so
## each is one cluster, of any shape, anywhere. The harder something pulls, the more of these it gets
## to choose from.
func _scatter_biomes(rng: RandomNumberGenerator, pulls: Dictionary) -> bool:
	var least := {}
	for biome: String in pulls:
		least[biome] = int(Data.balance.floor.biome_min_rooms)
	if has_mod("overgrown"):
		var most := pulls.keys().filter(func(biome: String) -> bool: return pulls[biome] == pulls.values().max())
		rules.favored = most[rng.randi() % most.size()]
		pulls[rules.favored] += int(Data.spores.mods.overgrown.pull)
		least[rules.favored] = int(Data.spores.mods.overgrown.least_rooms)
	var best: Dictionary[Vector2i, String] = {}
	var best_score := -1
	for i in 1 + int(Data.spores.tries_per_pull) * pulls.values().reduce(func(sum: int, pull: int) -> int: return sum + pull):
		var spread := _spread(rng)
		var sizes := {}
		for biome: String in pulls:
			sizes[biome] = spread.values().count(biome)
		if pulls.keys().any(func(biome: String) -> bool: return sizes[biome] < least[biome]):
			continue
		var score := 0
		for biome: String in pulls:
			score += sizes[biome] * pulls[biome]
		if score > best_score:
			best_score = score
			best = spread
	for cell in best:
		rooms[cell].biome = best[cell]
	return not best.is_empty()


func _spread(rng: RandomNumberGenerator) -> Dictionary[Vector2i, String]:
	var found: Dictionary[Vector2i, String] = {}
	var left := dungeon_cells()
	for biome in biomes:
		found[left.pop_at(rng.randi() % left.size())] = biome
	while not left.is_empty():
		var at := rng.randi() % left.size()
		var doors := rooms[left[at]].doors
		var next := left[at] + doors[rng.randi() % doors.size()]
		if found.has(next):
			found[left.pop_at(at)] = found[next]
	return found


## Dead ends that are far enough for a miniboss or a safe room.
func _far_ends(cells: Array[Vector2i]) -> Array[Vector2i]:
	return cells.filter(func(cell: Vector2i) -> bool: return rooms[cell].doors.size() == 1 and rooms[cell].depth >= int(Data.balance.floor.safe_room_min_depth))


## Every biome has its miniboss at its farthest dead end and a safe room at another one. Safe rooms
## are at least safe_rooms_apart rooms from each other.
func _place_ends(rng: RandomNumberGenerator) -> bool:
	var limits: Dictionary = Data.balance.floor
	var safe: Array[Vector2i] = []
	for biome in biomes:
		var ends: Array[Vector2i] = []
		for cell in _far_ends(biome_cells(biome)):
			ends.insert(rng.randi_range(0, ends.size()), cell)
		if ends.size() < 2:
			return false
		var lair := ends[0]
		for cell in ends:
			if rooms[cell].depth > rooms[lair].depth:
				lair = cell
		ends.erase(lair)
		ends = ends.filter(func(cell: Vector2i) -> bool:
			return safe.all(func(other: Vector2i) -> bool: return rooms_between(cell, other) >= int(limits.safe_rooms_apart)))
		if ends.is_empty():
			return false
		safe.append(ends[0])
		rooms[lair].kind = Kind.MINIBOSS
		rooms[lair].layout = "open"
		rooms[ends[0]].kind = Kind.SAFE
		rooms[ends[0]].layout = "safe"
		rooms[ends[0]].cleared = true
		rooms[ends[0]].stew = null if has_mod("famine") else Stew.new()
	return true


## The nearest safe room gets an elite room right in front of it. The others are at least as long a
## walk, but can be reached without meeting any elites. Further elite rooms are optional detours.
func _place_elites(rng: RandomNumberGenerator) -> bool:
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
		if rooms[cell].kind == Kind.FIGHT and rooms[cell].depth >= int(Data.balance.floor.elite_min_depth) and cell not in taken:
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


## Some biomes have rooms with high ground, and a safe room of their own.
func _pick_maps(rng: RandomNumberGenerator) -> void:
	var left: Array = []
	for cell in dungeon_cells():
		var room := rooms[cell]
		var place: Dictionary = Data.biomes[room.biome]
		room.mirrored = rng.randf() < 0.5
		if room.kind == Kind.SAFE:
			room.map = place.get("safe_map", "")
		elif room.kind == Kind.FIGHT and place.has("maps") and rng.randf() < Data.balance.floor.map_share:
			if left.is_empty():
				left = place.maps.duplicate()
			room.map = left.pop_at(rng.randi() % left.size())
