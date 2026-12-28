extends "res://scripts/game/room_art.gd"
## A room whose scenery grows out of its walls, for biomes that say so in biomes.json. Stones are piled along every wall and ledge,
## large ones at the back and small ones spilling onto the floor, with plants, roots and glowing
## mushrooms in between. Nothing stands alone on open ground. The rules only see the room's tiles.

const DAYLIGHT_SHAFT := preload("res://art/grown/daylight.gdshader")
const GROUND := preload("res://art/grown/ground.gdshader")
const PIXELS := Vector2(HALF * 2 + Vector2i.ONE) * SIZE
const LARGE: Array[String] = ["giant_1", "stump", "", "giant_2"]  # "" is a pile of rocks
const PANELS := {3: ["panel_1", "panel_2", "panel_3", "panel_4", "panel_5"], 2: ["half_1", "half_2"], 1: ["short_1"]}  # by tiles
const AGAINST_WALLS: Array[String] = ["rack_1", "rack_2", "rack_3", "rack_4", "rack_5", "rack_6", "rack_7", "rock_1"]
const PANEL_FOOT := Vector2(0, 13)
const SHAFTS := 3
const SHAFT_SIZE := Vector2(300, 260)
const SAME_CORNER := 8.0  # tiles between large things that belong together
const MARGIN := 2  # tiles of rock outside the room
const TINTS: Array[Color] = [Color(0.95, 0.97, 1.0), Color(0.5, 0.54, 0.66), Color(0.27, 0.3, 0.42), Color(0.14, 0.15, 0.25)]
const MOST_LIGHTS := 40
const SURFACES := ["soil", "flagstones", "beach", "cobbles", "dunes"]
const COLORS := {"soil": ["#131c25", "#1b292f", "#243437", "#2e403d"], "moss": ["#162521", "#1f3728", "#2a4a2e", "#385c33"]}

## From biomes.json, `grown`: where its pictures are, how many cabbages it has, and its colors.
var theme := {}
var high: Dictionary[Vector2i, bool] = {}
var rims: Dictionary[Vector2i, bool] = {}
var stairs: Dictionary[Vector2i, bool] = {}
var _ground: Dictionary[Vector2i, bool] = {}
var _taken: Dictionary[Vector2i, bool] = {}  # something large stands there
var _steps: Dictionary[Vector2i, int] = {}  # tiles to the nearest ground
var _lights: Array[Vector3] = []  # x, y and radius
var _flat: Array[Array] = []  # what lies on the ground: picture, spot, flipped, color
var _tints: Array[Color] = []  # of the walls, from the first row to the last
var _paint := Color.WHITE  # over everything made of stone
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _material := ShaderMaterial.new()
var _mids: Array[Texture2D]
var _pebbles: Array[Texture2D]
var _covered: Dictionary[Vector2i, bool] = {}  # walls that a panel stands in front of
var _corner_of: Dictionary[Vector2i, String] = {}  # next to large things, what kind of corner it is
var _shafts: Array[Vector3] = []  # x, y and size


func _art(id: String) -> Texture2D:
	return load("res://art/grown/%s%s.png" % [theme.get("art", ""), id])


func pictures(kind: String, count: int) -> Array[Texture2D]:
	var all: Array[Texture2D] = []
	for i in count:
		all.append(_art("%s_%d" % [kind, i + 1]))
	return all


func grow(tiles: TileMapLayer, look: String, doors: Array[Vector2i], dangerous: Array[Vector2i]) -> void:
	_doors = doors
	_dangerous = dangerous
	z_index = tiles.z_index
	tiles.self_modulate.a = 0.0
	_tints = TINTS
	if theme.has("tints"):
		_tints.assign(theme.tints.map(func(code: String) -> Color: return Color(code)))
	if theme.has("warm"):
		_paint = Color(1.12, 1.06, 0.98)  # the pieces are blue-ish by default
	_mids = pictures("mid", 9)
	_pebbles = pictures("pebble", 8)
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
	if theme.has("panels"):
		_panel_walls()
	_pile_walls()
	_pile_rims()
	_place_large(crates)
	_plant_feet()
	_plant_meadows()
	if theme.has("daylight"):
		_let_daylight_in()
	_add_gates()
	if tiles.get_cell_atlas_coords(Vector2i.ZERO) == WAY_OUT:
		show_way_out()
	_add_ground()


## Four in a square, or three in a row, become one large thing, others a heap of stones.
func _place_large(crates: Array[Vector2i]) -> void:
	var left := crates.duplicate()
	left.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	if theme.has("corners"):
		_furnish(left)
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
		_put(_art(LARGE[last]), foot, Color.WHITE)
		if LARGE[last].begins_with("giant"):
			_light(foot - Vector2(0, 6), 120.0)


## Large things that stand near each other make a corner: one to sleep in, to eat, to work or to store.
## A room has two kinds at most. What is left are single crates.
func _furnish(left: Array[Vector2i]) -> void:
	var kinds: Array = theme.corners.keys()
	var first := _rng.randi() % kinds.size()
	var second := (first + _rng.randi_range(1, kinds.size() - 1)) % kinds.size()
	var next := [kinds[first], kinds[second]]
	var stock := {}  # what a kind has not shown yet
	var known: Dictionary[Vector2i, String] = {}
	for cell: Vector2i in left.duplicate():
		if not SQUARE.all(func(part: Vector2i) -> bool: return cell + part in left):
			continue
		var kind := ""
		for other in known:
			if kind == "" and Vector2(other - cell).length() < SAME_CORNER:
				kind = known[other]
		if kind == "":
			kind = next.pop_front()
			next.append(kind)
		known[cell] = kind
		for part in SQUARE:
			left.erase(cell + part)
		if stock.get(kind, []).is_empty():
			stock[kind] = theme.corners[kind].large.duplicate()
		var foot := (Vector2(cell) + Vector2(0.5, 1.0)) * SIZE + Vector2(0, 12)
		var id: String = stock[kind].pop_front()
		_put(_art(id), foot, Color.WHITE)
		if id in theme.corners[kind].get("rug", []):
			_flat.push_front([_art("rug"), Rect2((foot - Vector2(64, 46)).round(), _art("rug").get_size()), _rng.randf() < 0.5, Color.WHITE])
		_light(foot - Vector2(0, 14), 105.0)
		for y in range(-2, 4):
			for x in range(-2, 4):
				_corner_of[cell + Vector2i(x, y)] = kind


## Walls you see from the front are built of timber and stone, with things standing against them.
func _panel_walls() -> void:
	for y in range(-HALF.y, HALF.y):
		var run: Array[Vector2i] = []
		for x in range(-HALF.x, HALF.x + 2):
			var cell := Vector2i(x, y)
			if x <= HALF.x and _shows_front(cell):
				run.append(cell)
				continue
			if run.size() > 1:  # a single step stays a heap of stones
				_panel(run)
			run = []


func _shows_front(cell: Vector2i) -> bool:
	var below := cell + Vector2i.DOWN
	if rims.has(cell):
		return not rims.has(below) and not stairs.has(below) and _ground.has(below) and rims.has(cell + Vector2i.UP)
	return not _ground.has(cell) and _ground.has(below) and not _is_doorway(cell) and not _is_doorway(below) and not SQUARE.any(func(part: Vector2i) -> bool: return _is_pillar(cell - part))


func _panel(run: Array[Vector2i]) -> void:
	var left := run.size()
	var at := Vector2(run[0]) * SIZE + Vector2(-SIZE / 2.0, 0) + PANEL_FOOT
	var ledge := rims.has(run[0])
	var tint := Color(0.86, 0.86, 0.9) if ledge else _tints[0]
	var last := ""
	while left > 0:
		var tiles := 3 if left == 3 or left > 4 else mini(left, 2)
		var names: Array = PANELS[tiles]
		var id: String = names[_rng.randi() % names.size()]
		if id == last and tiles == 3:
			id = names[(names.find(id) + 1) % names.size()]
		last = id
		var panel := _panel_at(id, at, tint)
		if id in ["panel_2", "panel_3", "half_2"]:
			_light(at + Vector2(7, 6), 70.0)
		if tiles == 3 and not ledge and _rng.randf() < 0.4:
			var rope := Sprite2D.new()
			rope.texture = _art("rope_%d" % _rng.randi_range(1, 3))
			rope.position = Vector2(50, -panel.texture.get_height() + 8.0 + rope.texture.get_height() / 2.0)
			panel.add_child(rope)
		at.x += tiles * SIZE
		left -= tiles
	_panel_at("post", at - Vector2(13, 0), tint)
	for cell in run:
		_covered[cell] = true
		if not _ground.has(cell + Vector2i.UP) or rims.has(cell + Vector2i.UP):
			_covered[cell + Vector2i.UP] = true  # it is two tiles high
	if ledge or run.size() < 3:
		return
	var next := _rng.randi_range(0, 2)
	for i in run.size():
		var near_door := _door_cells().any(func(door: Vector2i) -> bool: return Vector2(door - run[i]).length() < 3.0)
		if i < next or i == 0 or i == run.size() - 1 or near_door:
			continue
		_put(_art(AGAINST_WALLS[_rng.randi() % AGAINST_WALLS.size()]), Vector2(run[i]) * SIZE + PANEL_FOOT + Vector2(_rng.randf_range(-5, 5), 3), _tints[0])
		next = i + _rng.randi_range(2, 5)


func _panel_at(id: String, corner: Vector2, tint: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _art(id)
	sprite.centered = false
	sprite.position = corner.round()
	sprite.offset = Vector2(0, -sprite.texture.get_height())
	sprite.modulate = tint
	props.append(sprite)
	return sprite


## Hatches above let some day in, far from each other and never over the middle.
func _let_daylight_in() -> void:
	var free: Array[Vector2i] = []
	for cell in _ground:
		var clear := Vector2(cell).length() > 4.0 and not _door_cells().any(func(door: Vector2i) -> bool: return Vector2(door - cell).length() < 6.0)
		for y in range(-2, 3):
			for x in range(-2, 3):
				clear = clear and _is_open(cell + Vector2i(x, y)) and high.has(cell + Vector2i(x, y)) == high.has(cell)
		if clear:
			free.append(cell)
	while _shafts.size() < SHAFTS and not free.is_empty():
		var cell: Vector2i = free[_rng.randi() % free.size()]
		free = free.filter(func(other: Vector2i) -> bool: return Vector2(other - cell).length() > 11.0)
		var spot := Vector2(cell) * SIZE
		_shafts.append(Vector3(spot.x, spot.y, _rng.randf_range(46, 60)))
		var shaft := ColorRect.new()
		var material_of := ShaderMaterial.new()
		material_of.shader = DAYLIGHT_SHAFT
		material_of.set_shader_parameter("tint", Color(theme.daylight))
		material_of.set_shader_parameter("size", SHAFT_SIZE)
		material_of.set_shader_parameter("seed", _rng.randf() * 90.0)
		shaft.material = material_of
		shaft.size = SHAFT_SIZE
		shaft.position = (spot - SHAFT_SIZE * Vector2(0.26, 0.93)).round()
		shaft.z_as_relative = false
		shaft.z_index = 1
		shaft.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shaft)


func _heap(cell: Vector2i) -> void:
	_put(_mids[_rng.randi() % _mids.size()], _around(cell, 2.0) + Vector2(0, 12), Color(0.85, 0.9, 1.0) * _paint)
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
	var pillars: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		if _is_pillar(cell):  # two by two in the open is one tall thing
			for part in SQUARE:
				pillars[cell + part] = true
			_put(talls[_rng.randi() % talls.size()], (Vector2(cell) + Vector2(0.5, 1.0)) * SIZE + Vector2(0, 14), _tints[0])
			_flat_on(_pebbles[_rng.randi() % _pebbles.size()], (Vector2(cell) + Vector2(1.3, 1.5)) * SIZE, _tints[0])
	for cell: Vector2i in cells:
		if pillars.has(cell) or _covered.has(cell):
			continue
		var away := _steps[cell]
		if away == 0 or away > _tints.size():
			continue
		var tint := _tints[away - 1]
		var before_ground := _ground.has(cell + Vector2i.UP) or _ground.has(cell + Vector2i.UP * 2) or _ground.has(cell + Vector2i.UP * 3)
		var spot := _around(cell, 5.0)
		if away == 1:  # not too far over the floor beside it
			spot.x += 11.0 * (int(_ground.has(cell + Vector2i.LEFT)) - int(_ground.has(cell + Vector2i.RIGHT)))
		var by_door := _door_cells().any(func(door: Vector2i) -> bool: return door != cell and Vector2(door - cell).length() < 1.9)
		if by_door:  # small ones, and out of the way
			if absi(cell.x) == HALF.x:
				spot.x = cell.x * SIZE - signi(cell.x) * 5.0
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


func _is_pillar(cell: Vector2i) -> bool:
	for y in range(-1, 3):
		for x in range(-1, 3):
			var inside := x in [0, 1] and y in [0, 1]
			if _ground.has(cell + Vector2i(x, y)) == inside or not inside and not _ground.has(cell + Vector2i(x, y)):
				return false
	return true


## The front of high ground: two rows of stacked stone, with a loose edge on top.
func _pile_rims() -> void:
	var rocks := pictures("rock", 6)
	for cell in rims:
		if _covered.has(cell):
			continue
		var spot := _around(cell, 3.0)
		if rims.has(cell + Vector2i.UP) and rims.has(cell + Vector2i.LEFT) or not rims.has(cell + Vector2i.DOWN) and cell.x % 2 == 0:
			_put(rocks[2 + _rng.randi() % 4], spot + Vector2(0, 12), Color(0.9, 0.93, 1.0) * _paint)
		else:
			_put(_mids[_rng.randi() % _mids.size()], spot + Vector2(0, 10), Color(0.8, 0.85, 0.95) * _paint)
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
		_flat.append([_art("stairs"), box.grow(SIZE / 2.0), false, Color.WHITE])


## The ring in the middle and the way in at a door have nothing tall in front of them.
func _is_kept_clear(cell: Vector2i) -> bool:
	return Vector2(cell).length() < 3.0 or _door_cells().any(func(door: Vector2i) -> bool: return Vector2(door - cell).length() < 2.5)


func _is_open(cell: Vector2i) -> bool:
	return _ground.has(cell) and not rims.has(cell) and not stairs.has(cell) and not _taken.has(cell)


## Small things where the ground meets stone, in groups: a stretch of mushrooms, then one of ferns.
func _plant_feet() -> void:
	var shrooms := pictures("shroom", 10)
	var ferns := pictures("fern", 10)
	var cabbages := pictures("cabbage", int(theme.get("cabbages", 3)))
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
				elif _corner_of.has(cell) and _rng.randf() < 0.75:  # what belongs to it
					var small: Array = theme.corners[_corner_of[cell]].small
					_put(cabbages[int(small[_rng.randi() % small.size()]) - 1], spot, Color.WHITE)
				elif kind > 0.12:
					var tall := _rng.randi_range(0, 3) if side != Vector2i.DOWN and _rng.randf() < 0.3 else _rng.randi_range(4, 9)
					_put(shrooms[tall], spot, Color.WHITE)
					if _rng.randf() < 0.45:
						_light(spot, _rng.randf_range(44, 80))
				elif kind > -0.22:
					_put(ferns[_rng.randi() % ferns.size()], spot, Color.WHITE)
				else:
					_put(cabbages[_rng.randi() % cabbages.size()], spot, Color.WHITE)
	var root: Texture2D = _art("root_1")
	for cell in _ground:  # roots come out from under the walls behind the room
		if _is_open(cell) and _steps.get(cell + Vector2i.UP, 0) == 1 and _rng.randf() < 0.16:
			_flat_on(root, Vector2(cell) * SIZE + Vector2(0, 20), Color(theme.get("root", "#999ebf")))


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
			_flat_on(tufts[_rng.randi() % tufts.size()], _around(cell, 17.0), Color(0.8, 0.9, 0.86) * _paint)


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
	for part: String in ["soil", "moss"]:
		_material.set_shader_parameter(part, PackedColorArray(theme.get(part, COLORS[part]).map(func(code: String) -> Color: return Color(code))))
	if theme.has("light"):
		_material.set_shader_parameter("glow", Color(theme.light))
	_material.set_shader_parameter("surface", SURFACES.find(theme.get("surface", "soil")))
	_material.set_shader_parameter("cover_from", theme.get("moss_from", 0.55))
	if theme.has("daylight"):
		_material.set_shader_parameter("daylight", Color(theme.daylight))
	_material.set_shader_parameter("shaft_count", _shafts.size())
	var hatches := PackedVector3Array(_shafts)
	hatches.resize(4)
	_material.set_shader_parameter("shafts", hatches)
	var sun: Array = theme.get("sun", [0, 0])
	_material.set_shader_parameter("sun", Vector2(sun[0], sun[1]))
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
	dark.color = Color(theme.get("dark", "#060710"))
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


## The ground does this one, in its own shades.
func _draw_light(_spot: Vector2, _color: Color) -> void:
	pass


## Light falls in through open doors, red if it's a dangerous one.
func set_doors(open: bool) -> void:
	super(open)
	_material.set_shader_parameter("doors_open", 1.0 if open else 0.0)
