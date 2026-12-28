extends Node2D
## Draws a room over its painted tiles, which stay invisible and keep all the rules: what blocks,
## where doors are, how paths go. So how a room looks can never change how it plays.
## A tile set is a strip in art/tiles, and data/tiles.json says which tile goes where. Tiles are drawn
## where four cells meet. A cell is ground (0), the top of a wall (1), or its front (2), which is what
## a wall shows when there is ground below it. The wall goes on outside, until the edge of the screen.
## A look also has patches: strips of 16 with another ground on top of the same one, by which of the
## four cells have it: 1 upper left, 2 upper right, 4 lower left, 8 lower right.

const Data := preload("res://scripts/core/data.gd")
const OLD_TILES := preload("res://art/tiles/kitchen.png")  # torches
const Ring := preload("res://scripts/game/ring.gd")
const LIGHT := preload("res://art/effects/light.png")
const FLOOR := preload("res://art/tiles/home_floor.png")
const GATE := "res://art/gates/%s_%s.png"
const SKULL := preload("res://art/ui/skull.png")
const SHADOW := preload("res://art/props/shadow.png")
const HALF := Data.ROOM_HALF
const AROUND := Vector2i(28, 17)  # how far the scenery goes, in tiles from the middle
const CRATE := Vector2i(4, 0)
const WALL := Vector2i(3, 0)
const WAY_OUT := Vector2i(7, 0)
const SIZE := 32
const DAYLIGHT := Color(1.0, 0.82, 0.5, 0.75)
const DANGER := Color(1.0, 0.12, 0.12, 0.95)
const DANGER_TINT := Color(1.0, 0.72, 0.72)
const LIGHT_SIZE := 210.0
const GATE_IN := 8.0  # how far those at the sides stand in the room
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const SQUARE: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]
const HOME := {
	"looks": [{"walls": "home", "patches": [], "decor": ["bread_shelf", "wine_rack", "candles"]}], "bits": [],
	"obstacles": ["grown/bakery/cabbage_1", "grown/bakery/cabbage_3", "grown/bakery/cabbage_5", "grown/bakery/cabbage_9", "home_crate"],
	"big": ["grown/bakery/stump", "grown/bakery/giant_2"],
}
const TORCH_EVERY := 3
const PATCH_FROM := 0.16  # of the noise, which goes from about -0.5 to 0.5
const PATCH_SCALE := 0.11
const BIT_CHANCE := 0.07
const BIT_CHANCE_BESIDE := 0.24  # next to a wall or something that stands there
const WALL_SHADOW := Color(0.05, 0.0, 0.1, 0.38)
const PROP_SHADOW := Color(1.0, 1.0, 1.0, 0.42)
const DARKER := 0.1  # per tile outside the room
const DARKEST := 0.72

static var _found: Dictionary[String, Dictionary] = {}  # per tile set, the tile for each surrounding

## Things that stand in the room. The room adds them itself, so that you can walk behind them.
var props: Array[Sprite2D] = []
## Which gates it has. A room at home has boards for a floor.
var gate := "kitchen"
var floor_picture: Texture2D

var _gates: Dictionary[Vector2i, Array] = {}  # the parts of each
var _hole: Texture2D  # what is behind an open one
var _side_hole: Texture2D

var _doors: Array[Vector2i]
var _dangerous: Array[Vector2i]
var _open := false
var _look: Texture2D
var _patches: Array[Texture2D] = []
var _patch_cells: Array[Dictionary] = []
var _walls: Dictionary[Vector2i, bool] = {}
var _tiles: Dictionary[Vector2i, int] = {}  # the tile between a cell and the three right and below
var _decor: Dictionary[Vector2i, Texture2D] = {}
var _torches: Array[Vector2i] = []
var _bits: Array[Array] = []  # picture, spot, flipped
var _shadows: Array[Rect2] = []
var _shade: ImageTexture
var _crates: Array[Vector2i] = []


## The same room always looks the same.
func setup(tiles: TileMapLayer, biome: String, cell: Vector2i, doors: Array[Vector2i], dangerous: Array[Vector2i]) -> void:
	_doors = doors
	_dangerous = dangerous
	z_index = tiles.z_index
	tiles.self_modulate.a = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([biome, cell])
	var place: Dictionary = Data.biomes[biome] if biome != "" else HOME
	var look: Dictionary = place.looks[rng.randi() % place.looks.size()]
	_look = _tile_set(look.walls)
	if biome != "":
		gate = biome
	elif floor_picture == null:
		floor_picture = FLOOR
	var crates: Array[Vector2i] = []
	var way_out := false
	var ground: Array[Vector2i] = []
	for spot in tiles.get_used_cells():
		var tile := tiles.get_cell_atlas_coords(spot)
		if tile == WALL and not spot in _door_cells():
			_walls[spot] = true
			continue
		if tile == CRATE:
			crates.append(spot)
		elif tile == WAY_OUT:
			way_out = true
		ground.append(spot)
	_pick_tiles(look.walls)
	for id: String in look.patches:
		_patches.append(_tile_set(id))
	_spread_patches(ground, rng)
	_place_bits(ground, crates, place.bits, rng)
	_place_props(crates, place, rng)
	_place_decor(look.decor, biome == "", rng)
	_make_shade(ground)
	_add_gates()
	var outside := Node2D.new()
	outside.z_index = -3  # below the next room, which slides over it
	outside.draw.connect(_draw_outside.bind(outside))
	add_child(outside)
	var shade := Sprite2D.new()
	shade.texture = _shade
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.scale = Vector2.ONE * SIZE
	add_child(shade)
	_crates = crates
	if way_out:
		show_way_out()


static func _tile_set(id: String) -> Texture2D:
	return load("res://art/tiles/%s.png" % id)


static func _picture(names: Array, rng: RandomNumberGenerator) -> Texture2D:
	var id: String = names[rng.randi() % names.size()]
	return load(("res://art/%s.png" if "/" in id else "res://art/props/%s.png") % id)


func _door_cells() -> Array:
	return _doors.map(func(side: Vector2i) -> Vector2i: return side * HALF)


## Outside, the wall goes on, and so does the way through a door.
func _is_wall(cell: Vector2i) -> bool:
	return _walls.has(cell.clamp(-HALF, HALF))


func _kind_of(cell: Vector2i) -> int:
	if not _is_wall(cell):
		return 0
	return 1 if _is_wall(cell + Vector2i.DOWN) else 2


func _pick_tiles(id: String) -> void:
	var kinds: Dictionary[Vector2i, int] = {}
	for y in range(-AROUND.y - 1, AROUND.y + 3):
		for x in range(-AROUND.x - 1, AROUND.x + 3):
			kinds[Vector2i(x, y)] = _kind_of(Vector2i(x, y))
	if not _found.has(id):
		_found[id] = {}
	var known := _found[id]
	for y in range(-AROUND.y, AROUND.y):
		for x in range(-AROUND.x, AROUND.x):
			var around := 0
			for down in range(-1, 3):
				for right in range(-1, 3):
					around = around * 3 + kinds[Vector2i(x + right, y + down)]
			if not known.has(around):
				known[around] = _best_tile(id, around)
			_tiles[Vector2i(x, y)] = known[around]


## The tile whose four corners fit, and as much as possible of what it says about the cells around.
static func _best_tile(id: String, around: int) -> int:
	var wanted: Array[int] = []
	for i in 16:
		wanted.push_front(around % 3)
		around /= 3
	var best := 0
	var best_score := -INF
	var all: Array = Data.tiles[id]
	for i in all.size():
		var score := 0.0
		for at in 16:
			var has := int(all[i][at])  # 9 is anything
			if has == 9:
				continue
			var inner: bool = at in [5, 6, 9, 10]
			if has != wanted[at]:
				score -= 1000.0 if inner else 5.0
			else:
				score += 1.0
		if score > best_score:
			best = i
			best_score = score
	return best


## Only where the wall is not in the way, as its tiles already have ground on them.
func _spread_patches(ground: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = PATCH_SCALE
	noise.fractal_octaves = 2
	noise.seed = rng.randi()
	for i in _patches.size():
		_patch_cells.append({})
	for spot in ground:
		var free := true
		for x in range(-1, 2):
			for y in range(-1, 2):
				free = free and not _is_wall(spot + Vector2i(x, y))
		if not free or absi(spot.x) >= HALF.x or absi(spot.y) >= HALF.y:
			continue
		var height := noise.get_noise_2dv(spot)
		if height > PATCH_FROM and _patches.size() > 0:
			_patch_cells[0][spot] = true
		elif height < -PATCH_FROM and _patches.size() > 1:
			_patch_cells[1][spot] = true
	if _patches.size() > 1:
		for spot: Vector2i in _patch_cells[1].keys():
			for x in range(-1, 2):
				for y in range(-1, 2):
					if _patch_cells[0].has(spot + Vector2i(x, y)):
						_patch_cells[1].erase(spot)


## Small things on the ground, mostly along walls and around what stands there.
func _place_bits(ground: Array[Vector2i], crates: Array[Vector2i], names: Array, rng: RandomNumberGenerator) -> void:
	if names.is_empty():
		return
	for spot in ground:
		if spot in crates or absi(spot.x) >= HALF.x or absi(spot.y) >= HALF.y:
			continue
		var beside := SIDES.any(func(side: Vector2i) -> bool: return _is_wall(spot + side) or spot + side in crates)
		if rng.randf() >= (BIT_CHANCE_BESIDE if beside else BIT_CHANCE):
			continue
		var picture := _picture(names, rng)
		var room_left := ((Vector2.ONE * SIZE - picture.get_size()) / 2.0).max(Vector2.ZERO)
		var middle := Vector2(spot) * SIZE + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * room_left
		_bits.append([picture, (middle - picture.get_size() / 2.0).round(), rng.randf() < 0.5])


## Four in a square become one big thing. Others that touch are never all the same.
func _place_props(crates: Array[Vector2i], place: Dictionary, rng: RandomNumberGenerator) -> void:
	var left := crates.duplicate()
	left.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var used: Dictionary[Vector2i, Texture2D] = {}
	while not left.is_empty():
		var spot: Vector2i = left[0]
		if not place.big.is_empty() and SQUARE.all(func(part: Vector2i) -> bool: return spot + part in left):
			for part in SQUARE:
				left.erase(spot + part)
			_stand(_picture(place.big, rng), Vector2(spot) + Vector2.ONE * 0.5, 2, rng)
			continue
		left.erase(spot)
		var picture := _picture(place.obstacles, rng)
		for i in 6:
			if picture != used.get(spot + Vector2i.LEFT) and picture != used.get(spot + Vector2i.UP):
				break
			picture = _picture(place.obstacles, rng)
		used[spot] = picture
		_stand(picture, Vector2(spot), 1, rng)


func _stand(picture: Texture2D, middle: Vector2, tiles_wide: int, rng: RandomNumberGenerator) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = picture
	sprite.flip_h = rng.randf() < 0.5
	sprite.position = middle * SIZE
	var foot := SIZE * tiles_wide / 2.0 - 2.0
	sprite.offset = Vector2(0, roundf(foot - picture.get_height() / 2.0))
	props.append(sprite)
	var width := picture.get_width() * 1.15
	var height := width * 0.42
	_shadows.append(Rect2(sprite.position + Vector2(-width * 0.46, foot - height * 0.62), Vector2(width, height)))


## On the front of walls, also of those inside the room.
func _place_decor(names: Array, torches: bool, rng: RandomNumberGenerator) -> void:
	for y in range(-HALF.y, HALF.y):
		var next := -HALF.x + rng.randi_range(1, 4)
		for x in range(-HALF.x + 1, HALF.x):
			var spot := Vector2i(x, y)
			if x < next or _kind_of(spot) != 2 or _kind_of(spot + Vector2i.LEFT) != 2 or _kind_of(spot + Vector2i.RIGHT) != 2:
				continue
			if torches and (names.is_empty() or _torches.size() <= _decor.size()):
				_torches.append(spot)
				next = x + TORCH_EVERY
			elif not names.is_empty():
				_decor[spot] = _picture(names, rng)
				next = x + (TORCH_EVERY if torches else rng.randi_range(5, 9))


## Gets darker further from the room, so it's clear where you can go.
func _make_shade(ground: Array[Vector2i]) -> void:
	var size := AROUND * 2 + Vector2i.ONE
	var steps: Dictionary[Vector2i, int] = {}
	var queue: Array[Vector2i] = []
	for spot in ground:
		if absi(spot.x) < HALF.x and absi(spot.y) < HALF.y:
			steps[spot] = 0
			queue.append(spot)
	var at := 0
	while at < queue.size():
		var spot := queue[at]
		at += 1
		for side in SIDES:
			var next := spot + side
			if not steps.has(next) and absi(next.x) <= AROUND.x and absi(next.y) <= AROUND.y:
				steps[next] = steps[spot] + 1
				queue.append(next)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for spot in steps:
		image.set_pixelv(spot + AROUND, Color(0.02, 0.01, 0.04, clampf((steps[spot] - 1) * DARKER, 0.0, DARKEST)))
	_shade = ImageTexture.create_from_image(image)


func show_way_out() -> void:
	var ring := Ring.new()
	ring.grow(_is_free)
	add_child(ring)


func _is_free(cell: Vector2i) -> bool:
	return not _is_wall(cell) and cell not in _crates


## Every door is a gate that stands in the wall. Those at the sides are seen at a slant, in two
## parts so that you walk between their posts, and the one below from behind, so it hides nothing.
func _add_gates() -> void:
	_hole = load(GATE % [gate, "open"])
	_side_hole = load(GATE % [gate, "side_dark"])
	for side in _doors:
		var middle := Vector2(side * HALF) * SIZE
		var parts: Array[Sprite2D] = []
		if side.x != 0:
			for part in 2:  # the near post, and the far one
				var sprite := _gate_part(middle + Vector2(0, 21 if part == 0 else -14))
				sprite.region_enabled = true
				sprite.flip_h = side.x > 0
				parts.append(sprite)
		else:
			parts.append(_gate_part(middle + Vector2(0, 18 if side.y < 0 else 15)))
		if side in _dangerous:
			var skull := Sprite2D.new()
			skull.texture = SKULL
			parts[0].add_child(skull)
			for part in parts:
				part.self_modulate = DANGER_TINT
		_gates[side] = parts
	_dress_gates()


func _gate_part(foot: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.position = foot
	props.append(sprite)
	return sprite


func _gate_picture(side: Vector2i) -> Texture2D:
	if side.x != 0:
		return load(GATE % [gate, "side_open" if _open else "side_closed"])
	if side.y > 0:
		return load(GATE % [gate, "south_open" if _open else "south_closed"])
	return load(GATE % [gate, "through" if _open else "closed"])


func _dress_gates() -> void:
	for side in _gates:
		var picture := _gate_picture(side)
		var size := picture.get_size()
		var middle := Vector2(side * HALF) * SIZE
		var parts := _gates[side]
		for i in parts.size():
			var sprite: Sprite2D = parts[i]
			sprite.texture = picture
			var corner := Vector2(-roundf(size.x / 2.0), -size.y)
			if side.x != 0:
				var half := floorf(size.x / 2.0)
				sprite.region_rect = Rect2(half * i, 0, size.x - half if i == 1 else half, size.y)
				corner.y += middle.y + 21.0 - sprite.position.y
				if (i == 1) == (side.x < 0):
					corner.x += half if side.x < 0 else size.x - half
				corner.x -= side.x * GATE_IN
			sprite.offset = corner
		if side in _dangerous:
			var on_top := Vector2(0, -size.y + 6.0)
			if side.x != 0:
				on_top = Vector2(-side.x * GATE_IN, -size.y + 22.0)
			elif side.y > 0:
				on_top.x = 9.0 - size.x / 2.0  # on a post
			parts[0].get_child(0).position = on_top


func set_doors(open: bool) -> void:
	_open = open
	_dress_gates()
	queue_redraw()


static func _room_rect() -> Rect2:
	return Rect2(-Vector2(HALF) * SIZE - Vector2.ONE * SIZE / 2.0, Vector2(HALF * 2 + Vector2i.ONE) * SIZE)


func _draw_outside(on: Node2D) -> void:
	for spot in _tiles:
		if absi(spot.x) > HALF.x - 1 or absi(spot.y) > HALF.y - 1 or spot.x < -HALF.x or spot.y < -HALF.y:
			on.draw_texture_rect_region(_look, Rect2(Vector2(spot) * SIZE, Vector2.ONE * SIZE), Rect2(_tiles[spot] * SIZE, 0, SIZE, SIZE))


func _draw() -> void:
	var all := _room_rect()
	for y in range(-HALF.y - 1, HALF.y + 1):
		for x in range(-HALF.x - 1, HALF.x + 1):
			var spot := Vector2i(x, y)
			var whole := Rect2(Vector2(spot) * SIZE, Vector2.ONE * SIZE)
			var part := whole.intersection(all)
			draw_texture_rect_region(_look, part, Rect2(part.position - whole.position + Vector2(_tiles[spot] * SIZE, 0), part.size))
			for i in _patches.size():
				var kind := 0
				for corner in 4:
					if _patch_cells[i].has(spot + SQUARE[corner]):
						kind += 1 << corner
				if kind > 0:
					draw_texture_rect_region(_patches[i], whole, Rect2(kind * SIZE, 0, SIZE, SIZE))
	if floor_picture != null:
		_draw_floor()
	_draw_wall_shadows()
	for bit in _bits:
		var picture: Texture2D = bit[0]
		var size := picture.get_size()
		draw_texture_rect(picture, Rect2(bit[1], Vector2(-size.x if bit[2] else size.x, size.y)), false)
	for shadow in _shadows:
		draw_texture_rect(SHADOW, shadow, false, PROP_SHADOW)
	for spot in _torches:
		_draw_old(spot, 12, Rect2(11, 2, 10, 26))
	for spot: Vector2i in _decor:
		var size := _decor[spot].get_size()
		draw_texture(_decor[spot], (Vector2(spot) * SIZE + Vector2(-size.x / 2.0, SIZE / 2.0 - 1.0 - size.y)).round())
	for side in _doors:
		_draw_door(side)


## The light comes from the upper left.
func _draw_wall_shadows() -> void:
	var none := Color(WALL_SHADOW, 0.0)
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			var spot := Vector2i(x, y)
			if _is_wall(spot):
				continue
			var corner := Vector2(spot) * SIZE - Vector2.ONE * SIZE / 2.0
			if _is_wall(spot + Vector2i.UP):
				_fade(Rect2(corner, Vector2(SIZE, 15)), WALL_SHADOW, none, true)
			if _is_wall(spot + Vector2i.LEFT):
				_fade(Rect2(corner, Vector2(11, SIZE)), WALL_SHADOW, none, false)


func _fade(box: Rect2, from: Color, to: Color, down: bool) -> void:
	var end := box.end
	draw_polygon(
		[box.position, Vector2(end.x, box.position.y), end, Vector2(box.position.x, end.y)],
		[from, from if down else to, to, to if down else from])


func _draw_old(cell: Vector2i, tile: int, part: Rect2) -> void:
	var corner := Vector2(cell) * SIZE - Vector2.ONE * SIZE / 2.0
	draw_texture_rect_region(OLD_TILES, Rect2(corner + part.position, part.size), Rect2(part.position + Vector2(tile * SIZE, 0), part.size))


func _draw_floor() -> void:
	var corner := _room_rect().position
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			var spot := Vector2i(x, y)
			if not _is_wall(spot):
				var box := Rect2(Vector2(spot) * SIZE - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE)
				draw_texture_rect_region(floor_picture, box, Rect2(box.position - corner, box.size))


## What is behind an open gate, and the light that falls in: red from a dangerous room.
func _draw_door(side: Vector2i) -> void:
	if not _open:
		return
	var middle := Vector2(side * HALF) * SIZE
	var size := _side_hole.get_size()
	if side == Vector2i.UP:
		draw_texture(_hole, _gates[side][0].position + _gates[side][0].offset)
	elif side.x != 0:
		draw_texture_rect(_side_hole, Rect2(middle + Vector2(-roundf(size.x / 2.0) - side.x * GATE_IN, 21.0 - size.y), size * Vector2(-side.x, 1.0)), false)
	_draw_light(middle - Vector2(side) * 22.0, DANGER if side in _dangerous else DAYLIGHT)


func _draw_light(spot: Vector2, color: Color) -> void:
	draw_texture_rect(LIGHT, Rect2(spot - Vector2.ONE * LIGHT_SIZE / 2.0, Vector2.ONE * LIGHT_SIZE), false, color)
