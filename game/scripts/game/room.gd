extends Node2D
## One screen-sized room: 27 x 15 tiles of floor inside walls, painted on the Tiles layer.
## (0, 0) is the middle. Doors and the way out are added here from the floor plan, so a painted
## layout only needs walls all round, with the middle and the tile inside each door left free.

const Data := preload("res://scripts/core/data.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const Loot := preload("res://scripts/core/loot.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Player := preload("res://scripts/game/player.gd")
const Enemy := preload("res://scripts/game/enemy.gd")
const RoomArt := preload("res://scripts/game/room_art.gd")
const Pickup := preload("res://scripts/game/pickup.gd")
const Usable := preload("res://scripts/game/usable.gd")
const OwnPage := preload("res://scripts/core/own_page.gd")
const Forage := preload("res://scripts/game/forage.gd")
const Stockpot := preload("res://scripts/game/stockpot.gd")
const WeaponDrop := preload("res://scripts/game/weapon_drop.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Mycelium := preload("res://scripts/game/mycelium.gd")
const SporePickup := preload("res://scripts/game/spore_pickup.gd")
const PartPickup := preload("res://scripts/game/part_pickup.gd")
const TornPage := preload("res://scripts/game/torn_page.gd")
const Scraps := preload("res://scripts/game/scraps.gd")
const Guardian := preload("res://scripts/game/guardian.gd")
const Homely := preload("res://scripts/game/homely.gd")
const Bomb := preload("res://scripts/game/bomb.gd")
const Chalk := preload("res://scripts/game/chalk.gd")
const GrownArt := preload("res://scripts/game/grown_art.gd")
const HallArt := preload("res://scripts/game/hall_art.gd")
const KITCHEN_FLOOR := preload("res://art/tiles/kitchen_floor.png")
const Steps := preload("res://scripts/game/steps.gd")
const Bolt := preload("res://scripts/game/bolt.gd")
const Flame := preload("res://scripts/game/flame.gd")
const EnemyGroup := preload("res://scripts/core/enemy_group.gd")
const ENEMY_SCENES := {
	"tomato": preload("res://scenes/tomato.tscn"), "onion": preload("res://scenes/onion.tscn"),
	"crab": preload("res://scenes/crab.tscn"), "popcorn": preload("res://scenes/popcorn.tscn"),
	"pea_pod": preload("res://scenes/pea_pod.tscn"), "pea": preload("res://scenes/pea.tscn"),
	"garlic": preload("res://scenes/garlic.tscn"), "egg": preload("res://scenes/egg.tscn"),
	"clam": preload("res://scenes/clam.tscn"), "carrot": preload("res://scenes/carrot.tscn"),
	"chili": preload("res://scenes/chili.tscn"), "rat": preload("res://scenes/rat.tscn"),
	"lemon": preload("res://scenes/lemon.tscn"), "kettle": preload("res://scenes/kettle.tscn"),
	"pufferfish": preload("res://scenes/pufferfish.tscn"), "honey": preload("res://scenes/honey.tscn"),
	"dough": preload("res://scenes/dough.tscn"), "dough_half": preload("res://scenes/dough.tscn"),
	"dough_quarter": preload("res://scenes/dough.tscn"),
	"cactus": preload("res://scenes/cactus.tscn"), "cactling": preload("res://scenes/cactling.tscn"),
	"scarab": preload("res://scenes/scarab.tscn"), "date_ball": preload("res://scenes/date_ball.tscn"),
	"scorpion": preload("res://scenes/scorpion.tscn"), "vulture": preload("res://scenes/vulture.tscn"),
	"twister": preload("res://scenes/twister.tscn"), "cobra": preload("res://scenes/cobra.tscn"),
	"gingerbread": preload("res://scenes/gingerbread.tscn"),
	"donut": preload("res://scenes/donut.tscn"),
	"cupcake": preload("res://scenes/cupcake.tscn"),
	"croissant": preload("res://scenes/croissant.tscn"),
	"macaron": preload("res://scenes/macaron.tscn"),
	"cake_queen": preload("res://scenes/cake_queen.tscn"),
	"macaron_twin": preload("res://scenes/macaron.tscn"),
	"guardian": preload("res://scenes/guardian.tscn"),
	"host": preload("res://scenes/own_guardian.tscn"), "own": preload("res://scenes/own_guardian.tscn"),
	"critic": preload("res://scenes/critic.tscn"), "plate": preload("res://scenes/plate.tscn"),
	"beetrice": preload("res://scenes/beetrice.tscn"), "sprout": preload("res://scenes/sprout.tscn"),
	"calamari": preload("res://scenes/calamari.tscn"), "baron": preload("res://scenes/baron.tscn"),
}
const Miniboss := preload("res://scripts/game/miniboss.gd")
const PICKUP_SCENE := preload("res://scenes/pickup.tscn")

const SPORE_SCENE := preload("res://scenes/spore_pickup.tscn")
const PART_SCENE := preload("res://scenes/part_pickup.tscn")
const PAGE_SCENE := preload("res://scenes/torn_page.tscn")
const GREY := Color(0.62, 0.6, 0.72)  # where a page keeps the world from remembering itself
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const PUFFBALL := preload("res://art/effects/puffball.png")
const BLAST_WARNING := Color(1.0, 0.35, 0.1, 0.35)
const WEAPON_DROP_SCENE := preload("res://scenes/weapon_drop.tscn")

const HALF := Data.ROOM_HALF
const SIZE := Vector2(1248, 672)  # with walls, in pixels
const CLOSED_DOOR := Vector2i(5, 0)  # tiles in kitchen.tres and dungeon.tres
const OPEN_DOOR := Vector2i(6, 0)
const CLOSED_ELITE_DOOR := Vector2i(9, 0)
const OPEN_ELITE_DOOR := Vector2i(10, 0)
const COLD := Color(0.5, 0.52, 0.68)  # the kitchen before the hearth is lit
const FIRE := {"damage": 10.0, "radius": 24.0, "apart": 22.0}
const WAY_OUT := Vector2i(7, 0)
const WALL := Vector2i(3, 0)
const FLOOR := Vector2i(0, 0)
const CRATE := Vector2i(4, 0)
const SPAWN_DISTANCE := 6.0  # tiles

signal cleared
signal announced(text: String)
signal door_used(side: Vector2i)
signal boss_came(boss: Miniboss)

var run: RunState
var info: FloorPlan.RoomInfo
var rules: Dictionary  # of this dungeon, see spore.gd
var _plan: FloorPlan
var elite_doors: Array[Vector2i] = []  # sides that lead to an elite room or a miniboss
var player: Player
var enemies: Array[Enemy] = []
var enemies_on := true  # practice only
var _active := false
var _respawn := 0.0
var _practice_turn := 0
var _miniboss_turn := 0
var _rng := RandomNumberGenerator.new()
var _grid := AStarGrid2D.new()
var _cell: Vector2i  # on the floor plan
var floor_box := Rect2(-18.5 * 32.0, -9.5 * 32.0, 37 * 32.0, 19 * 32.0)  # inside its walls
var _art: RoomArt
var _scraps: Scraps  # all over this room, while its page is torn
var rims: Dictionary[Vector2i, bool] = {}  # edges of high ground: nobody walks there, shots fly over
var high: Dictionary[Vector2i, bool] = {}
var stairs: Dictionary[Vector2i, bool] = {}

@onready var tiles: TileMapLayer = $Tiles


static func scene_for(layout: String) -> PackedScene:
	return load("res://scenes/rooms/%s.tscn" % layout)


## Call before adding the room to the tree.
func setup(state: RunState, plan: FloorPlan, cell: Vector2i) -> void:
	run = state
	info = plan.rooms[cell]
	_plan = plan
	rules = plan.rules
	if info.kind == FloorPlan.Kind.BOSS:
		rules = Spore.boss_rules({"level": run.host_level(), "mods": []} if not info.own.is_empty() else plan.boss_spore)
	elif info.mod != "":
		rules = Spore.rules(plan.spore, info.mod)
		rules.favored = plan.rules.favored
	_cell = cell
	for side in info.doors:
		if plan.rooms.has(cell + side) and plan.rooms[cell + side].is_dangerous():
			elite_doors.append(side)


func _ready() -> void:
	if info.map != "":
		_paint(Data.grown[info.map])
	if info.kind == FloorPlan.Kind.SAFE or is_end_of_course():
		tiles.set_cell(Vector2i.ZERO, 0, WAY_OUT)
	if info.biome != "" and Data.biomes[info.biome].has("maps"):
		var grown := GrownArt.new()
		_art = grown
		grown.gate = info.biome
		grown.theme = Data.biomes[info.biome].get("grown", {})
		grown.high = high
		grown.rims = rims
		grown.stairs = stairs
		grown.grow(tiles, "%s %s" % [info.biome, _cell], info.doors, elite_doors)
	elif info.kind == FloorPlan.Kind.BOSS:
		var hall := HallArt.new()
		_art = hall
		floor_box = HallArt.FLOOR_BOX
		hall.build(tiles)
	else:
		_art = RoomArt.new()
		if info.kind == FloorPlan.Kind.KITCHEN:
			_art.floor_picture = KITCHEN_FLOOR
		_art.setup(tiles, "" if info.kind == FloorPlan.Kind.SAFE else info.biome, _cell, info.doors, elite_doors)
	add_child(_art)
	for prop in _art.props:
		add_child(prop)
	_set_doors(info.cleared)
	if info.kind == FloorPlan.Kind.PRACTICE:
		$Chalk.visible = Data.testing
		_keep_enemies_in()
	_build_grid()
	for node in get_children():
		if node is Usable:
			node.setup(run)
		if node is Stockpot:
			node.stew = info.stew
			if info.stew == null:
				node.free()  # Famine
	for drop in info.drops:
		if drop.has("spore"):
			_add_spore(drop.spore, drop.position)
		elif drop.has("part"):
			_add_part(drop.part, drop.position)
		elif drop.has("page"):
			_add_page(drop.page, drop.position)
		elif drop.has("weapon"):
			add_weapon(drop.weapon, drop.position)
		else:
			_add_pickup(drop.item, drop.position)
	info.drops.clear()
	_scatter_scraps()
	if info.staged.has("steps"):
		_teach(info.staged.steps)
	if info.kind == FloorPlan.Kind.KITCHEN:
		var homely := Homely.new()
		homely.setup(run.cooking)
		add_child(homely)
		_show_what_is_open()


## Behind which door a page is, you can see from the scraps in front of it.
func _scatter_scraps() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_cell)
	for side in info.doors:
		var next: FloorPlan.RoomInfo = _plan.rooms.get(_cell + side)
		if next != null and next.kind == FloorPlan.Kind.PAGE and not next.cleared:
			var few := Scraps.new()
			few.by_door(to_local(centre_of(side * (HALF - Vector2i.ONE))), side, rng)
			add_child(few)
	if info.kind != FloorPlan.Kind.PAGE or info.cleared:
		return
	var spots: Array[Vector2] = []
	for cell in floor_cells():
		spots.append(to_local(centre_of(cell)))
	_scraps = Scraps.new()
	_scraps.all_over(spots, rng)
	add_child(_scraps)
	_paint_all(GREY)


func _paint_all(paint: Color) -> void:
	for thing: Node2D in [_art] + _art.props:
		thing.modulate = paint


## The page is whole enough to read, and the room remembers its colors.
func _wake_up(spot: Vector2) -> void:
	_scraps.gather(spot)
	create_tween().tween_method(_paint_all, GREY, Color.WHITE, 1.2)


func _teach(lessons: Array) -> void:
	var steps := Steps.new()
	steps.steps = lessons
	steps.room = self
	steps.modulate = Color(1.0 / modulate.r, 1.0 / modulate.g, 1.0 / modulate.b)
	add_child(steps)


func _write(text: String, spot: Vector2) -> void:
	var chalk := Chalk.new()
	chalk.text = text
	chalk.strong = true
	chalk.font_size = 17
	chalk.modulate = Color(1.0 / modulate.r, 1.0 / modulate.g, 1.0 / modulate.b)  # readable in the dark
	chalk.position = spot
	add_child(chalk)


## A new game starts in a cold, empty kitchen that opens up run by run.
func _show_what_is_open() -> void:
	if not run.is_open("hearth"):
		modulate = COLD
	$ToPractice.visible = info.doors.has(FloorPlan.PRACTICE_CELL)
	$Chalk.visible = run.is_open("hearth")
	if not run.is_open("hearth"):
		_teach(Data.opening.kitchen)
		_write("Played before?  Press {skip} to skip the first night.", Vector2(0, 240))


## A wall of fire from top to bottom, too wide to walk through unharmed.
func _light_fires() -> void:
	for x: float in info.staged.get("fires", []):
		var y := -HALF.y * Data.TILE_PIXELS
		while y < HALF.y * Data.TILE_PIXELS:
			var spot := Vector2(x * Data.TILE_PIXELS + 5.0 * sin(y * 0.09), y)
			if not is_solid(cell_at(to_global(spot))) and not is_door(cell_at(to_global(spot))):
				var flame := Flame.new()
				flame.position = spot
				flame.setup(player, FIRE.damage, FIRE.radius, 0.01, INF)
				add_child(flame)
			y += FIRE.apart


## The player has arrived.
func enter(who: Player) -> void:
	player = who
	info.visited = true
	_active = true
	run.dungeon = rules if run.in_dungeon else {}
	player.start_room()
	player.room_centre = global_position
	player.room = self
	_light_fires()
	if info.kind == FloorPlan.Kind.MINIBOSS and not info.cleared:
		_spawn_minibosses()
	elif info.kind == FloorPlan.Kind.BOSS and not info.own.is_empty():
		_wake_later(spawn_enemy(OwnPage.to_kind("host", info.own), Vector2(0, -4) * Data.TILE_PIXELS, rules.health))
	elif info.kind == FloorPlan.Kind.BOSS:
		_spawn_critic()
	elif info.kind == FloorPlan.Kind.PAGE and not info.own.is_empty() and not info.cleared:
		_wake_later(spawn_enemy(OwnPage.to_kind("own", info.own), Vector2.ZERO, _health_factor()))
	elif info.kind == FloorPlan.Kind.PAGE and not info.cleared:
		_wake_later(spawn_enemy("guardian:" + info.recipe, Vector2.ZERO, _health_factor()))
	elif not info.cleared and info.staged.has("enemies"):
		for one: Dictionary in info.staged.enemies:
			spawn_enemy(one.kind, Vector2(one.x, one.y) * Data.TILE_PIXELS, _health_factor()).asleep = Data.balance.floor.wake_seconds
	elif not info.cleared:
		_spawn_group()


## With Company he brings a miniboss. He comes last, so he is the one the boss bar is about.
func _spawn_critic() -> void:
	if "company" in rules.mods:
		var company: Dictionary = Data.spores.boss_mods.company
		var side: int = [-1, 1].pick_random()
		_wake_later(spawn_enemy(EnemyGroup.minibosses().pick_random(), to_local(centre_of(Vector2i(int(company.x) * side, int(company.y)))), rules.health * company.health))
	var place: Dictionary = Data.balance.boss
	var critic := spawn_enemy(place.kind, Vector2(place.x, place.y) * Data.TILE_PIXELS, rules.health)
	critic.mods = rules.mods
	_wake_later(critic)


func _wake_later(boss: Enemy) -> void:
	boss.asleep = Data.balance.floor.miniboss_wakes
	boss.angry = rules.furious


## With Twin, a second one comes along from another biome.
func _spawn_minibosses() -> void:
	var kinds := lair_kinds(_plan, info)
	var health := _health_factor()
	for i in kinds.size():
		var spot := Vector2.ZERO
		if kinds.size() > 1:
			health = _health_factor() * Data.spores.mods.twin.health
			spot = to_local(centre_of(Vector2i(int(Data.spores.mods.twin.apart) * (2 * i - 1), 0)))
		_wake_later(spawn_enemy(kinds[i], spot, health))


static func lair_kinds(plan: FloorPlan, lair: FloorPlan.RoomInfo) -> Array[String]:
	var all := EnemyGroup.minibosses()
	var own: String = Data.biomes[lair.biome].miniboss
	var kinds: Array[String] = [own]
	if plan.has_mod("twin"):
		kinds.append(all[(all.find(own) + 1) % all.size()])
	return kinds


## A map from grown.json in letters: # wall, o something large, ^ high ground, = its edge, s stairs.
func _paint(map: Dictionary) -> void:
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			var cell := Vector2i(x, y)
			var letter: String = map.map[y + HALF.y][(-x if info.mirrored else x) + HALF.x]
			tiles.set_cell(cell, 0, WALL if letter == "#" else CRATE if letter == "o" else FLOOR)
			if letter == "^":
				high[cell] = true
			elif letter == "=":
				rims[cell] = true
			elif letter == "s":
				stairs[cell] = true
	for side in info.doors:
		_dig_from(side)
	if map.has("stockpot") and has_node("Stockpot"):
		$Stockpot.position = Vector2(-map.stockpot[0] if info.mirrored else map.stockpot[0], map.stockpot[1]) * Data.TILE_PIXELS
	var ledge := StaticBody2D.new()
	ledge.collision_layer = Player.LEDGE_LAYER | Player.ENEMY_WALL_LAYER
	ledge.collision_mask = 0
	for cell in rims:
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2.ONE * Data.TILE_PIXELS
		shape.position = Vector2(cell) * Data.TILE_PIXELS
		ledge.add_child(shape)
	add_child(ledge)


## Every door gets a way in, three tiles wide, through whatever wall the map has there.
func _dig_from(side: Vector2i) -> void:
	var across := Vector2i(side.y, side.x)
	var cell := side * (HALF - Vector2i.ONE)
	while tiles.get_cell_atlas_coords(cell) != FLOOR or rims.has(cell):
		for i in [-1, 0, 1]:
			var part: Vector2i = cell + across * i
			var by_ledge := FloorPlan.SIDES.any(func(next: Vector2i) -> bool: return high.has(part + next) or rims.has(part + next))
			if tiles.get_cell_atlas_coords(part) != FLOOR and (i == 0 or not by_ledge):
				tiles.set_cell(part, 0, FLOOR)
		cell -= side


func is_rim(point: Vector2) -> bool:
	return rims.has(cell_at(point))


## The nearest place below to land, for someone on the edge.
func landing(point: Vector2) -> Vector2:
	var best := Vector2.INF
	for cell in floor_cells():
		if not high.has(cell) and centre_of(cell).distance_to(point) < best.distance_to(point):
			best = centre_of(cell)
	return best


func is_high(point: Vector2) -> bool:
	return high.has(cell_at(point))


## Stops everything in here and remembers what was left on the floor.
func leave() -> void:
	_active = false
	process_mode = PROCESS_MODE_DISABLED
	for node in get_children():
		if node is Pickup and node.count > 0:
			info.drops.append({"item": node.item, "position": node.position})
		elif node is SporePickup and not node.is_queued_for_deletion():
			info.drops.append({"spore": node.spore, "position": node.position})
		elif node is PartPickup and not node.is_queued_for_deletion():
			info.drops.append({"part": node.part, "position": node.position})
		elif node is TornPage and not node.is_queued_for_deletion():
			info.drops.append({"page": node.recipe, "position": node.position})
		elif node is WeaponDrop:
			info.drops.append({"weapon": node.weapon, "position": node.position})


func _physics_process(delta: float) -> void:
	if not _active:
		return
	if info.kind == FloorPlan.Kind.PRACTICE and enemies_on and enemies.is_empty():
		_respawn -= delta
		if _respawn <= 0.0:
			next_practice_enemy()
	if info.cleared:
		for side in info.doors:
			if cell_at(player.global_position) == side * HALF:
				_active = false
				door_used.emit(side)
				return


## Every kind takes a turn. Some need company to show what they do. Returns the name.
func next_practice_enemy() -> String:
	set_enemies(false)
	enemies_on = true
	var kinds := EnemyGroup.kinds()
	var kind := kinds[_practice_turn % kinds.size()]
	_practice_turn += 1
	var stats: Dictionary = Data.balance.enemies[kind]
	spawn_enemy(kind, _spawn_spots().pick_random(), 1.0)
	if stats.has("practice_with"):
		spawn_enemy(stats.practice_with, _spawn_spots().pick_random(), 1.0)
	return stats.name


## Minibosses, the boss and the guardians take turns too. Returns the name.
func next_practice_miniboss() -> String:
	set_enemies(false)
	enemies_on = true
	var kinds := EnemyGroup.minibosses() + ([Data.balance.boss.kind] as Array[String])
	kinds.append_array(Data.twists.recipes.keys().map(func(id: String) -> String: return "guardian:" + id))
	kinds.append(OwnPage.to_kind("host", OwnPage.sample(_rng)))
	var kind := kinds[_miniboss_turn % kinds.size()]
	_miniboss_turn += 1
	spawn_enemy(kind, Vector2(6, 3) * Data.TILE_PIXELS, 1.0).asleep = Data.balance.floor.miniboss_wakes
	return "the guardian of " + Data.twists.recipes[kind.get_slice(":", 1)].name if kind.begins_with("guardian") else Data.balance.enemies[kind].name


## Turning enemies off in practice removes the current ones.
func set_enemies(on: bool) -> void:
	enemies_on = on
	_respawn = 0.0
	if not on:
		for enemy in enemies:
			enemy.queue_free()
		enemies.clear()


## The ring there leads further down, not home.
func is_end_of_course() -> bool:
	return _plan.course > 0 and info.kind == FloorPlan.Kind.PAGE and info.cleared


func is_at_way_out() -> bool:
	var open := info.kind == FloorPlan.Kind.SAFE or (info.kind == FloorPlan.Kind.BOSS and info.cleared) or is_end_of_course()
	return open and _active and cell_at(player.global_position) == Vector2i.ZERO


## The nearest thing in reach that E would do something with, or null.
func usable_nearby() -> Usable:
	if not _active or is_at_way_out():
		return null
	var nearest: Usable = null
	var best := INF
	for node in get_children():
		if node is Usable and node.prompt() != "":
			var distance: float = node.global_position.distance_to(player.global_position)
			if distance <= node.reach and distance < best:
				nearest = node
				best = distance
	return nearest


func _spawn_group() -> void:
	var limits: Dictionary = Data.balance.floor
	var amount := int(limits.enemies_base) + ceili(info.depth * limits.enemies_per_depth) + _rng.randi_range(0, 1)
	amount = mini(amount, int(limits.enemies_max)) + int(rules.enemies)
	if info.elite:
		amount += int(limits.elite_extra_enemies)
	var spots := _spawn_spots()
	spots.shuffle()
	var group := EnemyGroup.pick(_rng, amount, info.depth, info.biome)
	for i in mini(amount, spots.size()):
		var enemy := spawn_enemy(group[i], spots[i], _health_factor())
		enemy.asleep = limits.wake_seconds


func _health_factor() -> float:
	var limits: Dictionary = Data.balance.floor
	return rules.health * (rules.boss_health if info.kind == FloorPlan.Kind.MINIBOSS else 1.0) * (1.0 + info.depth * (limits.miniboss_health_per_room if info.kind in [FloorPlan.Kind.MINIBOSS, FloorPlan.Kind.PAGE] else limits.health_per_room))


## Enemies hit harder the further from the kitchen they are, up to a point. The Critic's numbers
## are his own.
## The kind of damage that hits here are half made of, or "" for only blunt.
func element() -> String:
	return Data.elements.biomes.get(info.biome, "")


func strike(spot: Vector2, damage: float) -> void:
	var bolt := Bolt.new()
	bolt.setup(player, damage)
	bolt.position = to_local(spot)
	add_child.call_deferred(bolt)


func _damage_factor() -> float:
	if info.kind == FloorPlan.Kind.BOSS:
		return 1.0
	var limits: Dictionary = Data.balance.floor
	return limits.enemy_damage * (1.0 + limits.damage_per_room * clampf(info.depth - 1, 0, limits.damage_rooms_most))


func spawn_enemy(kind: String, spot: Vector2, health_factor: float) -> Enemy:
	var enemy: Enemy = ENEMY_SCENES[kind.get_slice(":", 0)].instantiate()
	enemy.setup(kind, health_factor, info.elite)
	if info.kind in [FloorPlan.Kind.FIGHT, FloorPlan.Kind.MINIBOSS, FloorPlan.Kind.BOSS, FloorPlan.Kind.PAGE]:
		enemy.toughen(rules.damage * _damage_factor(), rules.quick)
	enemy.position = spot
	enemy.target = player
	enemy.find_way = next_step
	enemy.spawn = func(what: String, where: Vector2) -> Enemy: return spawn_enemy(what, to_local(where), health_factor)
	enemy.steal = _steal
	enemy.find_food = _food
	enemy.far_spot = _far_spot
	enemy.died.connect(_on_enemy_died.bind(enemy))
	enemy.left.connect(_on_enemy_left.bind(enemy))
	enemy.announced.connect(announced.emit)
	add_child(enemy)
	enemies.append(enemy)
	if enemy is Miniboss:
		boss_came.emit(enemy)
	return enemy


## Free floor tiles that aren't close to the player.
func _spawn_spots() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for cell in floor_cells():
		var spot := to_local(centre_of(cell))
		if to_global(spot).distance_to(player.global_position) >= SPAWN_DISTANCE * Data.TILE_PIXELS:
			spots.append(spot)
	return spots


## In practice it only pretends.
func _steal() -> String:
	return run.lose_one(_rng) if run.in_dungeon else "butter:2"


func _food() -> Array[Node2D]:
	var found: Array[Node2D] = []
	for node in get_children():
		if node is Pickup and node.count > 0:
			found.append(node)
	return found


## Next to a wall, as far from the player as possible.
func _far_spot() -> Vector2:
	var best := player.global_position
	for cell in floor_cells():
		var by_wall := FloorPlan.SIDES.any(func(side: Vector2i) -> bool: return tiles.get_cell_atlas_coords(cell + side) == RoomArt.WALL)
		if by_wall and centre_of(cell).distance_to(player.global_position) > best.distance_to(player.global_position):
			best = centre_of(cell)
	return best


## It got away, so it leaves nothing.
func _on_enemy_left(enemy: Enemy) -> void:
	enemies.erase(enemy)
	enemy.queue_free()
	if info.kind == FloorPlan.Kind.PRACTICE:
		_respawn = Data.balance.practice_respawn_seconds
	elif enemies.is_empty() and not info.cleared:
		_clear()
		_drop_spore(cell_at(enemy.global_position))
		_drop_page(cell_at(enemy.global_position))
		_drop_part(cell_at(enemy.global_position))


func _on_enemy_died(enemy: Enemy) -> void:
	enemies.erase(enemy)
	enemy.queue_free()
	if is_instance_valid(player):
		player.attacks.passives.killed(enemy)
	if info.kind == FloorPlan.Kind.PRACTICE:
		_respawn = Data.balance.practice_respawn_seconds
		return
	if "volatile" in rules.mods and enemy._stats.has("weight"):
		_leave_blast(enemy.position)
	if enemy.carrying != "":
		_add_pickup(enemy.carrying, to_local(centre_of(_free_tile_near(cell_at(enemy.global_position)))))
	for item in enemy.eaten:
		_add_pickup(item, to_local(centre_of(_free_tile_near(cell_at(enemy.global_position)))))
	if enemy.ingredient() != "":
		_drop_loot(cell_at(enemy.global_position), enemy.ingredient())
	if enemies.is_empty() and not info.cleared:
		_clear()
		_drop_spore(cell_at(enemy.global_position))
		_drop_page(cell_at(enemy.global_position))
		_drop_part(cell_at(enemy.global_position))


func _drop_loot(cell: Vector2i, own: String) -> void:
	var less: bool = info.refilled and "restless" not in rules.mods
	var items := Loot.roll_refilled(_rng, info.depth, own, info.elite) if less else Loot.roll(_rng, info.depth, own, info.is_dangerous() or info.kind == FloorPlan.Kind.PAGE, info.biome, rules)
	var rare := "" if less else Loot.roll_rare(_rng, info.depth, rules, "miniboss" if info.kind == FloorPlan.Kind.MINIBOSS else "elite" if info.elite else "enemy")
	if rare != "":
		items.append(rare)
	if not less and info.kind == FloorPlan.Kind.MINIBOSS and rules.level >= int(Data.traits.sure_from) and not items.any(func(item: String) -> bool: return Data.trait_of(item) != ""):
		items.append(Loot.with_trait(_rng, Data.make_item(own, 3), rules, true))
	# Whoever guards a recipe that needs a trait has the ingredient with it, so luck can't keep it from you.
	var needed := Data.mix_trait(info.recipe) if info.kind == FloorPlan.Kind.PAGE else {}
	if not needed.is_empty() and rules.level >= int(Data.traits.sure_from):
		items.append(Data.make_item(own if needed.on == "" else str(needed.on), 3, needed.id))
	for item in items:
		_add_pickup(item, to_local(centre_of(_free_tile_near(cell))))
	if less:
		return
	var weapon := Loot.roll_weapon(_rng, info.is_dangerous(), run.secondary, run.unlocked, rules.weapons)
	if weapon != "":
		add_weapon(weapon, to_local(centre_of(_free_tile_near(cell))))


## Minibosses always leave one, and elite rooms sometimes do. The last miniboss also leaves a boss
## Spore, and the others sometimes. Never before the Mycelium is awake.
func _drop_spore(cell: Vector2i) -> void:
	if info.refilled or (run.critic_wins == 0 and rules.level == 0):
		return
	var level := maxi(rules.level, 1)
	if info.kind == FloorPlan.Kind.MINIBOSS:
		var beat_all := _plan.beat_every_miniboss()
		if beat_all or _rng.randf() * 100.0 < Data.spores.boss_percent:
			_add_spore(Spore.make(_rng, level, 0, true), to_local(centre_of(_free_tile_near(cell))))
		level = Spore.next_level(_rng, rules.level, beat_all, run.deepest())
	elif not info.elite or _rng.randf() * 100.0 >= rules.elite_spores:
		return
	_add_spore(Spore.make(_rng, level), to_local(centre_of(_free_tile_near(cell))))


## What a guardian kept. Beetrice has the very first one.
func _drop_page(cell: Vector2i) -> void:
	var spot := to_local(centre_of(_free_tile_near(cell)))
	if not info.own.is_empty():
		if info.kind == FloorPlan.Kind.PAGE:
			_wake_up(spot)
	elif info.kind == FloorPlan.Kind.PAGE:
		_add_page(info.recipe, spot)
		_wake_up(spot)
	elif _plan.is_first_night and info.kind == FloorPlan.Kind.MINIBOSS and Data.opening.page in run.cooking.untold():
		_add_page(Data.opening.page, spot)


## Heads from minibosses and guardians, handles from elite rooms. See parts.json.
func _drop_part(cell: Vector2i) -> void:
	if info.refilled or _plan.is_first_night:
		return
	var what := ""
	if info.kind == FloorPlan.Kind.PAGE or (info.kind == FloorPlan.Kind.MINIBOSS and _rng.randf() * 100.0 < Data.parts.head_percent):
		what = "head"
	elif info.elite and _rng.randf() * 100.0 < Data.parts.handle_percent:
		what = "handle"
	var part := run.roll_part(_rng, what) if what != "" else ""
	if part != "":
		_add_part(part, to_local(centre_of(_free_tile_near(cell))))


func _add_part(part: String, spot: Vector2) -> void:
	var pickup: PartPickup = PART_SCENE.instantiate()
	pickup.setup(run, part)
	pickup.position = spot
	add_child(pickup)


func _add_page(recipe: String, spot: Vector2) -> void:
	var page: TornPage = PAGE_SCENE.instantiate()
	page.setup(run, recipe)
	page.position = spot
	add_child(page)


func _add_spore(spore: Dictionary, spot: Vector2) -> void:
	var pickup: SporePickup = SPORE_SCENE.instantiate()
	pickup.setup(run, spore)
	pickup.position = spot
	pickup.taken.connect(announced.emit)
	add_child(pickup)


## Volatile. Shown like any other attack, and hurts everyone near it.
func _leave_blast(spot: Vector2) -> void:
	var mod: Dictionary = Data.spores.mods.volatile
	var bomb: Bomb = BOMB_SCENE.instantiate()
	bomb.position = spot
	bomb.setup(spot, mod.seconds, Data.pixels(mod.radius), func(centre: Vector2) -> void:
		Feel.sound("explode")
		player.attacks.specials.exploded(centre, Data.pixels(mod.radius))
		for victim in player._fighters_seen_from(centre, centre, Data.pixels(mod.radius), Player.PLAYER_LAYER | Player.ENEMY_LAYER):
			victim.take_hit(Hit.new(roundf(mod.damage * rules.damage if victim == player else mod.damage_to_enemies * rules.health)).of("fire")))
	bomb.get_node("Marker").color = BLAST_WARNING
	bomb.get_node("Sprite").texture = PUFFBALL
	add_child(bomb)


func _clear() -> void:
	info.cleared = true
	_set_doors(true)
	if info.kind == FloorPlan.Kind.BOSS:
		_reward()
	elif is_end_of_course():
		_reward_course()
	for item: String in info.staged.get("gifts", []):
		_add_pickup(item, _spot_near(Vector2i.ZERO))
	cleared.emit()


## Something with a trait, and a rare one from where those start.
func _reward_course() -> void:
	tiles.set_cell(Vector2i.ZERO, 0, WAY_OUT)
	_art.show_way_out()
	var ids: Array = info.own.ingredients
	_add_pickup(Loot.with_trait(_rng, Data.make_item(ids[_rng.randi() % ids.size()], 3), rules, true), _spot_near(Vector2i(-2, 3)))
	var rare := Data.rare(rules.level)
	if not rare.is_empty():
		_add_pickup(Data.make_item(rare[_rng.randi() % rare.size()], 3), _spot_near(Vector2i(2, 3)))


## The best ingredients there are, around a way out. After a boss Spore there is more, and the way
## to the next level.
func _reward() -> void:
	tiles.set_cell(Vector2i.ZERO, 0, WAY_OUT)
	_art.show_way_out()
	var ids := Data.ingredients.keys().filter(func(id: String) -> bool: return id not in Data.rare())
	var items: Array[String] = []
	for i in int(rules.drops):
		items.append(Data.make_item(ids[_rng.randi() % ids.size()], 3))
	var rare := Data.rare(rules.level)
	for i in int(rules.rares):
		items.append(Data.make_item(rare[_rng.randi() % rare.size()], 3))
	var in_row := int(Data.balance.boss.drops_in_row)
	for i in items.size():
		var row := i / in_row
		var length := mini(items.size() - row * in_row, in_row)
		_add_pickup(items[i], _spot_near(Vector2i(i % in_row * 4 - length * 2 + 2, mini(2 + row * 2, HALF.y - 1))))
	if info.own.is_empty():
		run.boss_level = maxi(run.boss_level, rules.level)
	for i in int(rules.spores):
		_add_spore(Spore.make(_rng, mini(rules.level + 1, maxi(rules.level, run.deepest()))), _spot_near(Vector2i(3 * i - 3, -2)))
	if rules.level >= int(Data.traits.sure_from):
		_offer_traits(ids)
	for i in int(rules.gifts):
		var weapons: Array = Data.weapons.keys().filter(func(id: String) -> bool: return Data.is_secondary(id) and id != run.secondary)
		var new: Array = weapons.filter(func(id: String) -> bool: return id not in run.unlocked)
		add_weapon((weapons if new.is_empty() else new).pick_random(), _spot_near(Vector2i(3, -2)))


## Three ingredients with a different trait each. The others go once you take one.
func _offer_traits(ids: Array) -> void:
	var names: Array = Data.traits.traits.keys()
	var offered: Array[Pickup] = []
	for i in 3:
		var id: String = ids.pop_at(_rng.randi() % ids.size())
		var spot := _spot_near(Vector2i(i * 7 - 7, -5))
		var item := Data.make_item(id, 3, names.pop_at(_rng.randi() % names.size()))
		offered.append(_add_pickup(item, spot))
		_write("%s\n%s" % [Data.item_name(item), Data.traits.traits[Data.trait_of(item)].short], spot + Vector2(0, 40))
	_write("Take one", _spot_near(Vector2i(0, -5)) + Vector2(0, -48))
	for one in offered:
		one.rivals = offered


func _spot_near(cell: Vector2i) -> Vector2:
	return to_local(centre_of(_free_tile_near(cell)))


func _add_pickup(item: String, spot: Vector2) -> Pickup:
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.setup(run, item, 1)
	pickup.position = spot
	add_child(pickup)
	return pickup


func add_weapon(id: String, spot: Vector2) -> void:
	var drop: WeaponDrop = WEAPON_DROP_SCENE.instantiate()
	drop.holding(id)
	drop.setup(run)
	drop.position = spot
	add_child(drop)


## What a Forager's Plate finds: two flavors that one of yours can become.
func offer_forage(about: Dictionary) -> void:
	var both: Array[Forage] = []
	for i in 2:
		var one := Forage.new()
		one.from = about.from
		one.to = about.to[i]
		one.position = _spot_near(Vector2i(i * 6 - 3, 3))
		one.setup(run)
		one.rivals = both
		both.append(one)
		add_child(one)


## The nearest floor tile without a drop on it, so none of them hide each other.
## Never the way out, where E would be needed twice.
func _free_tile_near(start: Vector2i) -> Vector2i:
	var taken: Array[Vector2i] = []
	if info.kind in [FloorPlan.Kind.SAFE, FloorPlan.Kind.BOSS] or _plan.course > 0:
		taken.append(Vector2i.ZERO)
	for node in get_children():
		if node is Forage or node is WeaponDrop or node is SporePickup or node is PartPickup or node is TornPage or (node is Pickup and node.count > 0):
			taken.append(cell_at(node.global_position))
	var queue: Array[Vector2i] = [start]
	for cell in queue:
		var on_floor := not is_door(cell) and not is_solid(cell)
		if cell not in taken and on_floor:
			return cell
		for side in FloorPlan.SIDES:
			# What flies can die over a wall, and then the way to the floor leads through it.
			if cell + side not in queue and not is_door(cell + side) and (not on_floor or not is_solid(cell + side)):
				queue.append(cell + side)
	return start


func _set_doors(open: bool) -> void:
	_art.set_doors(open)
	for side in info.doors:
		var tile := OPEN_DOOR if open else CLOSED_DOOR
		if side in elite_doors:
			tile = OPEN_ELITE_DOOR if open else CLOSED_ELITE_DOOR
		tiles.set_cell(side * HALF, 0, tile)


## Practice doors stay open during a fight, so something else has to stop enemies there.
func _keep_enemies_in() -> void:
	for side in info.doors:
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2.ONE * Data.TILE_PIXELS
		var wall := StaticBody2D.new()
		wall.collision_layer = Player.ENEMY_WALL_LAYER
		wall.collision_mask = 0
		wall.position = to_local(centre_of(side * HALF))
		wall.add_child(shape)
		add_child(wall)


func _build_grid() -> void:
	_grid.region = tiles.get_used_rect()
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for cell in tiles.get_used_cells():
		if is_solid(cell) or is_door(cell):
			_grid.set_point_solid(cell)


func is_door(cell: Vector2i) -> bool:
	return absi(cell.x) >= HALF.x or absi(cell.y) >= HALF.y


func is_solid(cell: Vector2i) -> bool:
	if rims.has(cell):
		return true
	var tile := tiles.get_cell_tile_data(cell)
	return tile == null or tile.get_collision_polygons_count(0) > 0


func floor_cells() -> Array[Vector2i]:
	return tiles.get_used_cells().filter(func(cell: Vector2i) -> bool: return not is_solid(cell) and not is_door(cell))


func cell_at(point: Vector2) -> Vector2i:
	return tiles.local_to_map(tiles.to_local(point))


func centre_of(cell: Vector2i) -> Vector2:
	return tiles.to_global(tiles.map_to_local(cell))


## The next tile to walk to on the way around walls and crates.
func next_step(from: Vector2, to: Vector2) -> Vector2:
	var path := _grid.get_id_path(cell_at(from), cell_at(to), true)
	return centre_of(path[1]) if path.size() > 1 else to
