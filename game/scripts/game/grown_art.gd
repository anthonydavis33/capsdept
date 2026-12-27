extends "res://scripts/game/room_art.gd"
## A room whose scenery grows out of its walls, for biomes that say so in biomes.json. Stones are piled along every wall and ledge,
## large ones at the back and small ones spilling onto the floor, with plants, roots and glowing
## mushrooms in between. Nothing stands alone on open ground. The rules only see the room's tiles.

const GROUND := preload("res://art/grown/ground.gdshader")
const ART := "res://art/grown/%s.png"
const PIXELS := Vector2(HALF * 2 + Vector2i.ONE) * SIZE
const LARGE: Array[String] = ["giant_1", "stump", "", "giant_2"]  # "" is a pile of rocks
const MARGIN := 2  # tiles of rock outside the room
const TINTS: Array[Color] = [Color(0.95, 0.97, 1.0), Color(0.5, 0.54, 0.66), Color(0.27, 0.3, 0.42), Color(0.14, 0.15, 0.25)]
const MOST_LIGHTS := 40

var high: Dictionary[Vector2i, bool] = {}
var rims: Dictionary[Vector2i, bool] = {}
var stairs: Dictionary[Vector2i, bool] = {}
var _ground: Dictionary[Vector2i, bool] = {}
var _taken: Dictionary[Vector2i, bool] = {}  # something large stands there
var _steps: Dictionary[Vector2i, int] = {}  # tiles to the nearest ground
var _lights: Array[Vector3] = []  # x, y and radius
var _flat: Array[Array] = []  # what lies on the ground: picture, spot, flipped, color
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _material := ShaderMaterial.new()
var _mids := pictures("mid", 9)
var _pebbles := pictures("pebble", 8)


static func pictures(kind: String, count: int) -> Array[Texture2D]:
	var all: Array[Texture2D] = []
	for i in count:
		all.append(load(ART % ("%s_%d" % [kind, i + 1])))
	return all


func grow(tiles: TileMapLayer, look: String, doors: Array[Vector2i], dangerous: Array[Vector2i]) -> void:
	_doors = doors
	_dangerous = dangerous
	z_index = tiles.z_index
	tiles.self_modulate.a = 0.0
	_rng.seed = hash(look)
	_noise.seed = _rng.randi()
	_noise.frequency = 0.13
	var crates: Array[Vector2i] = []
	for cell in tiles.get_used_cells():
		var tile := tiles.get_cell_atlas_coords(cell)
		if tile == WALL and cell not in _door_cells():
			continue
		_ground[cell] = true
		if tile == CRATE:
			crates.append(cell)
			_taken[cell] = true
	_measure()
	_pile_walls()
	_pile_rims()
	_place_large(crates)
	_plant_feet()
	_plant_meadows()
	if tiles.get_cell_atlas_coords(Vector2i.ZERO) == WAY_OUT:
		show_way_out()
	_add_ground()


## Four in a square, or three in a row, become one large thing, others a heap of stones.
func _place_large(crates: Array[Vector2i]) -> void:
	var left := crates.duplicate()
	left.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var last := _rng.randi() % LARGE.size()
	while not left.is_empty():
		var cell: Vector2i = left[0]
		var square: Array[Vector2i] = [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]
		if not square.all(func(part: Vector2i) -> bool: return part in left):
			left.erase(cell)
			_heap(cell)
			continue
		for part in square:
			left.erase(part)
		last = (last + _rng.randi_range(1, LARGE.size() - 1)) % LARGE.size()
		var foot := (Vector2(cell) + Vector2(0.5, 1.0)) * SIZE + Vector2(0, 12)
		if LARGE[last] == "":
			for part in square:
				_heap(part)
			continue
		_put(load(ART % LARGE[last]), foot, Color.WHITE)
		if LARGE[last].begins_with("giant"):
			_light(foot - Vector2(0, 6), 120.0)


func _heap(cell: Vector2i) -> void:
	_put(_mids[_rng.randi() % _mids.size()], _around(cell, 2.0) + Vector2(0, 12), Color(0.85, 0.9, 1.0))
	_put(_pebbles[_rng.randi() % _pebbles.size()], _around(cell, 9.0) + Vector2(0, 16), Color(0.85, 0.88, 0.95))


func _measure() -> void:
	var queue: Array[Vector2i] = []
	for cell in _ground:
		_steps[cell] = 0
		queue.append(cell)
	var at := 0
	while at < queue.size():
		var cell := queue[at]
		at += 1
		for side in SIDES:
			var next := cell + side
			if not _steps.has(next) and absi(next.x) <= HALF.x + MARGIN and absi(next.y) <= HALF.y + MARGIN and not _is_doorway(next):
				_steps[next] = _steps[cell] + 1
				queue.append(next)


## The way through a door goes on outside.
func _is_doorway(cell: Vector2i) -> bool:
	return _doors.any(func(side: Vector2i) -> bool: return (cell - side * HALF) * side >= Vector2i.ZERO and ((side.x != 0 and cell.y == 0 and signi(cell.x) == side.x and absi(cell.x) >= HALF.x) or (side.y != 0 and cell.x == 0 and signi(cell.y) == side.y and absi(cell.y) >= HALF.y)))


## Its foot is at the spot. Whatever is lower on the screen is in front.
func _put(picture: Texture2D, spot: Vector2, tint: Color) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = picture
	sprite.flip_h = _rng.randf() < 0.5
	sprite.position = spot.round()
	sprite.offset = Vector2(0, -floorf(picture.get_height() / 2.0) + 4.0)
	sprite.modulate = tint
	props.append(sprite)


func _around(cell: Vector2i, shake: float) -> Vector2:
	return Vector2(cell) * SIZE + Vector2(_rng.randf_range(-shake, shake), _rng.randf_range(-shake, shake))


## Walls behind the room are high, those in front of it low, so they never hide a fight.
func _pile_walls() -> void:
	var rocks := pictures("rock", 6)
	var talls := pictures("tall", 3)
	var cells := _steps.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var placed: Array[Vector2] = []
	for cell: Vector2i in cells:
		var away := _steps[cell]
		if away == 0 or away > TINTS.size():
			continue
		var tint := TINTS[away - 1]
		var before_ground := _ground.has(cell + Vector2i.UP) or _ground.has(cell + Vector2i.UP * 2) or _ground.has(cell + Vector2i.UP * 3)
		var spot := _around(cell, 5.0)
		if away == 1:  # not too far over the floor beside it
			spot.x += 11.0 * (int(_ground.has(cell + Vector2i.LEFT)) - int(_ground.has(cell + Vector2i.RIGHT)))
		var by_door := _door_cells().any(func(door: Vector2i) -> bool: return door != cell and Vector2(door - cell).length() < 1.9)
		if by_door:  # small ones, and out of the way
			_put(_mids[_rng.randi_range(3, 8)], spot + Vector2(signi(cell.x) if absi(cell.x) == HALF.x else signi(cell.x) * 8, 12), tint)
			continue
		if before_ground:
			_put(_mids[_rng.randi_range(3, 8)] if _rng.randf() < 0.75 else _mids[0], spot + Vector2(0, 14), tint)
			_put(_pebbles[_rng.randi() % _pebbles.size()], spot + Vector2(_rng.randf_range(-16, 16), 18), tint)
			continue
		var near := placed.any(func(other: Vector2) -> bool: return absf(other.x - spot.x) < 44.0 and absf(other.y - spot.y) < 26.0)
		if near:
			_put(_mids[_rng.randi() % _mids.size()], spot + Vector2(0, 12), tint)
			continue
		placed.append(spot)
		_put(talls[_rng.randi() % 3] if _rng.randf() < 0.16 else rocks[_rng.randi() % rocks.size()], spot + Vector2(0, 12), tint)


## The front of high ground: two rows of stacked stone, with a loose edge on top.
func _pile_rims() -> void:
	var rocks := pictures("rock", 6)
	for cell in rims:
		var spot := _around(cell, 3.0)
		if rims.has(cell + Vector2i.UP) and rims.has(cell + Vector2i.LEFT) or not rims.has(cell + Vector2i.DOWN) and cell.x % 2 == 0:
			_put(rocks[2 + _rng.randi() % 4], spot + Vector2(0, 12), Color(0.9, 0.93, 1.0))
		else:
			_put(_mids[_rng.randi() % _mids.size()], spot + Vector2(0, 10), Color(0.8, 0.85, 0.95))
	var left := stairs.keys()
	while not left.is_empty():  # each flight of stairs is one picture
		var flight: Array[Vector2i] = [left[0]]
		for cell in flight:
			left.erase(cell)
			for side in SIDES:
				if cell + side in left and cell + side not in flight:
					flight.append(cell + side)
		var box := Rect2(Vector2(flight[0]) * SIZE, Vector2.ZERO)
		for cell in flight:
			box = box.expand(Vector2(cell) * SIZE)
		_flat.append([load(ART % "stairs"), box.grow(SIZE / 2.0), false, Color.WHITE])


## The ring in the middle and the way in at a door have nothing tall in front of them.
func _is_kept_clear(cell: Vector2i) -> bool:
	return Vector2(cell).length() < 3.0 or _door_cells().any(func(door: Vector2i) -> bool: return Vector2(door - cell).length() < 2.5)


func _is_open(cell: Vector2i) -> bool:
	return _ground.has(cell) and not rims.has(cell) and not stairs.has(cell) and not _taken.has(cell)


## Small things where the ground meets stone, in groups: a stretch of mushrooms, then one of ferns.
func _plant_feet() -> void:
	var shrooms := pictures("shroom", 10)
	var ferns := pictures("fern", 10)
	var cabbages := pictures("cabbage", 3)
	for cell in _ground:
		if not _is_open(cell) or _is_doorway(cell) or absi(cell.x) == HALF.x or _is_kept_clear(cell):
			continue
		for side in SIDES:
			var stone := cell + side
			if _is_open(stone) or stairs.has(stone) or _is_doorway(stone):
				continue
			var base := Vector2(cell) * SIZE + Vector2(side) * 13.0
			var kind := _noise.get_noise_2d(cell.x * 1.7, cell.y * 1.7)
			for i in _rng.randi_range(1, 3):
				var spot := base + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-5, 5))
				if side == Vector2i.UP:
					spot.y += 4.0
				if _rng.randf() < 0.45:
					_flat_on(_pebbles[_rng.randi() % _pebbles.size()], spot, Color(0.85, 0.88, 0.95))
				elif kind > 0.12:
					var tall := _rng.randi_range(0, 3) if side != Vector2i.DOWN and _rng.randf() < 0.3 else _rng.randi_range(4, 9)
					_put(shrooms[tall], spot, Color.WHITE)
					if _rng.randf() < 0.45:
						_light(spot, _rng.randf_range(44, 80))
				elif kind > -0.22:
					_put(ferns[_rng.randi() % ferns.size()], spot, Color.WHITE)
				else:
					_put(cabbages[_rng.randi() % cabbages.size()], spot, Color.WHITE)
	var root: Texture2D = load(ART % "root_1")
	for cell in _ground:  # roots come out from under the walls behind the room
		if _is_open(cell) and _steps.get(cell + Vector2i.UP, 0) == 1 and _rng.randf() < 0.16:
			_flat_on(root, Vector2(cell) * SIZE + Vector2(0, 20), Color(0.6, 0.62, 0.75))


func _flat_on(picture: Texture2D, spot: Vector2, tint: Color) -> void:
	_flat.append([picture, Rect2((spot - picture.get_size() / 2.0).round(), picture.get_size()), _rng.randf() < 0.5, tint])


## Low plants that you walk through, thick in the middle and thin at the edges.
func _plant_meadows() -> void:
	var tufts := pictures("tuft", 6)
	for cell in _ground:
		if not _is_open(cell) or Vector2(cell).length() < 2.5:
			continue
		var thick := _noise.get_noise_2d(cell.x + 50, cell.y * 1.3) - 0.14
		if thick <= 0.0:
			continue
		for i in ceili(minf(thick * 20.0, 4.0)):
			_flat_on(tufts[_rng.randi() % tufts.size()], _around(cell, 17.0), Color(0.8, 0.9, 0.86))


func _light(spot: Vector2, radius: float) -> void:
	if _lights.size() < MOST_LIGHTS:
		_lights.append(Vector3(spot.x, spot.y, radius))


func show_way_out() -> void:
	_lights.push_front(Vector3(0, 0, 130))
	super()


func _is_free(cell: Vector2i) -> bool:
	return _is_open(cell)


func _add_ground() -> void:
	var image := Image.create_empty(HALF.x * 2 + 1, HALF.y * 2 + 1, false, Image.FORMAT_RGB8)
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			var cell := Vector2i(x, y)
			var up := 1.0 if high.has(cell) else 0.0
			image.set_pixelv(cell + HALF, Color(1.0 if _ground.has(cell) else 0.0, up, 1.0 if rims.has(cell) else 0.0))
	_material.shader = GROUND
	_material.set_shader_parameter("cells", ImageTexture.create_from_image(image))
	_material.set_shader_parameter("soft", ImageTexture.create_from_image(image))
	_material.set_shader_parameter("room", PIXELS)
	_material.set_shader_parameter("drift", float(_rng.randi() % 500))
	var spots := PackedVector3Array(_lights)
	_material.set_shader_parameter("light_count", spots.size())
	spots.resize(MOST_LIGHTS)
	_material.set_shader_parameter("lights", spots)
	var ways := PackedVector3Array()
	for side in _doors:
		ways.append(Vector3(side.x * HALF.x * SIZE, side.y * HALF.y * SIZE, 1.0 if side in _dangerous else 0.0))
	_material.set_shader_parameter("door_count", ways.size())
	ways.resize(4)
	_material.set_shader_parameter("doors", ways)
	var dark := ColorRect.new()  # what is behind the rocks
	dark.color = Color(0.024, 0.027, 0.063)
	dark.size = PIXELS + Vector2.ONE * SIZE * MARGIN * 2
	dark.position = -dark.size / 2.0
	dark.z_index = -1
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	var ground := ColorRect.new()
	ground.material = _material
	ground.size = PIXELS
	ground.position = -PIXELS / 2.0
	ground.show_behind_parent = true
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)


func _draw() -> void:
	for thing in _flat:
		var box: Rect2 = thing[1]
		if thing[2]:
			box.size.x *= -1.0
		draw_texture_rect(thing[0], box, false, thing[3])
	for side in _doors:
		_draw_door(side)


## Light falls in through open doors, red if it's a dangerous one.
func set_doors(open: bool) -> void:
	super(open)
	_material.set_shader_parameter("doors_open", 1.0 if open else 0.0)
