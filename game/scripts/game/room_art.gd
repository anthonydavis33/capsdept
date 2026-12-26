extends Node2D
## Draws a room over its painted tiles, which stay invisible and keep all the rules: what blocks,
## where doors are, how paths go. So how a room looks can never change how it plays.
## A tile set in art/tiles is a strip of 16 pictures, one for each way four neighbours can be wall or
## floor: 1 upper left, 2 upper right, 4 lower left, 8 lower right. Each is drawn where four tiles meet.

const Data := preload("res://scripts/core/data.gd")
const OLD_TILES := preload("res://art/tiles/kitchen.png")  # crates, torches and the way out
const DOOR := preload("res://art/props/door.png")
const DANGER_DOOR := preload("res://art/props/danger_door.png")
const SKULL := preload("res://art/ui/skull.png")
const HALF := Vector2i(14, 8)
const CRATE := Vector2i(4, 0)
const WALL := Vector2i(3, 0)
const WAY_OUT := Vector2i(7, 0)
const SIZE := 32
const OPENING := Color(0.0, 0.0, 0.0, 0.4)
const DANGER := Color(0.75, 0.05, 0.1, 0.4)
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const DECOR_EVERY := 5  # tiles along the top wall

var _tiles: TileMapLayer
var _doors: Array[Vector2i]
var _dangerous: Array[Vector2i]
var _open := false
var _look: Texture2D
var _walls: Dictionary[Vector2i, bool] = {}
var _props: Dictionary[Vector2i, Texture2D] = {}
var _torches: Array[Vector2i] = []
var _way_out := false


## The same room always looks the same.
func setup(tiles: TileMapLayer, biome: String, cell: Vector2i, doors: Array[Vector2i], dangerous: Array[Vector2i]) -> void:
	_tiles = tiles
	_doors = doors
	_dangerous = dangerous
	z_index = tiles.z_index
	tiles.self_modulate.a = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([biome, cell])
	var looks: Array = Data.biomes[biome].tiles if biome != "" else ["home"]
	_look = load("res://art/tiles/%s.png" % looks[rng.randi() % looks.size()])
	var crates: Array[Vector2i] = []
	for spot in tiles.get_used_cells():
		var tile := tiles.get_cell_atlas_coords(spot)
		if tile == WALL and not spot in _door_cells():
			_walls[spot] = true
		elif tile == CRATE:
			crates.append(spot)
		elif tile == WAY_OUT:
			_way_out = true
	if biome == "":
		for spot in crates:
			_props[spot] = null
		for x in range(-HALF.x + 2, HALF.x, 3):
			_torches.append(Vector2i(x, -HALF.y))
		return
	# Crates that touch are the same thing.
	while not crates.is_empty():
		var picture: Texture2D = _prop(Data.biomes[biome].obstacles, rng)
		var group: Array[Vector2i] = [crates.pop_back()]
		for spot in group:
			_props[spot] = picture
			for side in SIDES:
				if spot + side in crates:
					crates.erase(spot + side)
					group.append(spot + side)
	for x in range(-HALF.x + 2, HALF.x - 1, DECOR_EVERY):
		var spot := Vector2i(x + rng.randi_range(0, 2), -HALF.y)
		if spot not in _door_cells():
			_props[spot] = _prop(Data.biomes[biome].decor, rng)


func _prop(names: Array, rng: RandomNumberGenerator) -> Texture2D:
	return load("res://art/props/%s.png" % names[rng.randi() % names.size()])


func _door_cells() -> Array:
	return _doors.map(func(side: Vector2i) -> Vector2i: return side * HALF)


## Above a carpet, if there is one.
func show_way_out() -> void:
	var picture := AtlasTexture.new()
	picture.atlas = OLD_TILES
	picture.region = Rect2(WAY_OUT.x * SIZE, 0, SIZE, SIZE)
	var hatch := Sprite2D.new()
	hatch.texture = picture
	hatch.z_index = 2
	add_child(hatch)


func set_doors(open: bool) -> void:
	_open = open
	queue_redraw()


func _is_wall(cell: Vector2i) -> bool:
	if absi(cell.x) > HALF.x or absi(cell.y) > HALF.y:
		# Outside, the wall goes on, and so does the way through a door.
		cell = cell.clamp(-HALF, HALF)
	return _walls.has(cell)


func _draw() -> void:
	var all := Rect2(-Vector2(HALF) * SIZE - Vector2.ONE * SIZE / 2.0, Vector2(HALF * 2 + Vector2i.ONE) * SIZE)
	for y in range(-HALF.y, HALF.y + 2):
		for x in range(-HALF.x, HALF.x + 2):
			var kind := int(_is_wall(Vector2i(x - 1, y - 1))) + 2 * int(_is_wall(Vector2i(x, y - 1))) + 4 * int(_is_wall(Vector2i(x - 1, y))) + 8 * int(_is_wall(Vector2i(x, y)))
			var whole := Rect2(Vector2(x - 1, y - 1) * SIZE, Vector2.ONE * SIZE)
			var part := whole.intersection(all)
			draw_texture_rect_region(_look, part, Rect2(part.position - whole.position + Vector2(kind * SIZE, 0), part.size))
	for spot in _torches:
		if _walls.has(spot):
			_draw_old(spot, 12, Rect2(11, 2, 10, 26))
	for side in _doors:
		_draw_door(side)
	if _way_out:
		_draw_old(Vector2i.ZERO, WAY_OUT.x, Rect2(0, 0, SIZE, SIZE))
	var spots := _props.keys()
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y)
	for spot: Vector2i in spots:
		var picture := _props[spot]
		if picture == null:
			_draw_old(spot, CRATE.x, Rect2(0, 0, SIZE, SIZE))
		else:
			var size := picture.get_size()
			draw_texture(picture, (Vector2(spot) * SIZE + Vector2(-size.x / 2.0, SIZE / 2.0 - size.y)).round())


func _draw_old(cell: Vector2i, tile: int, part: Rect2) -> void:
	var corner := Vector2(cell) * SIZE - Vector2.ONE * SIZE / 2.0
	draw_texture_rect_region(OLD_TILES, Rect2(corner + part.position, part.size), Rect2(part.position + Vector2(tile * SIZE, 0), part.size))


func _draw_door(side: Vector2i) -> void:
	var middle := Vector2(side * HALF) * SIZE
	var dangerous := side in _dangerous
	if not _open:
		var picture := DANGER_DOOR if dangerous else DOOR
		draw_rect(Rect2(middle - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE), OPENING)
		draw_texture(picture, (middle - picture.get_size() / 2.0).round())
		return
	draw_rect(Rect2(middle - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE), DANGER if dangerous else OPENING)
	if dangerous:
		draw_texture(SKULL, (middle - SKULL.get_size() / 2.0).round())
