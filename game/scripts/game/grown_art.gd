extends "res://scripts/game/room_art.gd"
## Look test: a room whose scenery grows out of its walls. Stones are piled along every wall and ledge,
## large ones at the back and small ones spilling onto the floor, with plants, roots and glowing
## mushrooms in between. Nothing stands alone on open ground. The rules only see the room's tiles.

const GROUND := preload("res://art/grown/ground.gdshader")
const ART := "res://art/grown/%s.png"
const PIXELS := Vector2(HALF * 2 + Vector2i.ONE) * SIZE
const MARGIN := 5  # tiles of rock outside the room
const TINTS: Array[Color] = [Color(0.95, 0.97, 1.0), Color(0.5, 0.54, 0.66), Color(0.27, 0.3, 0.42), Color(0.14, 0.15, 0.25)]
const THREAD := Color(0.72, 0.9, 0.95)
const MOST_LIGHTS := 40

var high: Dictionary[Vector2i, bool] = {}
var rims: Dictionary[Vector2i, bool] = {}
var stairs: Dictionary[Vector2i, bool] = {}
var _ground: Dictionary[Vector2i, bool] = {}
var _taken: Dictionary[Vector2i, bool] = {}  # something large stands there
var _steps: Dictionary[Vector2i, int] = {}  # tiles to the nearest ground
var _lights: Array[Vector3] = []  # x, y and radius
var _flat: Array[Array] = []  # what lies on the ground: picture, spot, flipped, color
var _ring: Texture2D = load(ART % "ring")
var _threads: Array[PackedVector2Array] = []
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


static func pictures(kind: String, count: int) -> Array[Texture2D]:
	var all: Array[Texture2D] = []
	for i in count:
		all.append(load(ART % ("%s_%d" % [kind, i + 1])))
	return all


func grow(tiles: TileMapLayer, layout: Dictionary, doors: Array[Vector2i]) -> void:
	_doors = doors
	_open = true
	z_index = tiles.z_index
	tiles.self_modulate.a = 0.0
	_rng.seed = 7
	_noise.seed = 3
	_noise.frequency = 0.13
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			var cell := Vector2i(x, y)
			match layout.map[y + HALF.y][x + HALF.x]:
				"#":
					continue
				"^":
					high[cell] = true
				"=":
					rims[cell] = true
				"s":
					stairs[cell] = true
				"o":
					_taken[cell] = true
			_ground[cell] = true
	_measure()
	_pile_walls()
	_pile_rims()
	for giant: Array in layout.giants:
		var spot := Vector2(giant[0], giant[1]) * SIZE
		_put(load(ART % ("giant_%d" % giant[2])), spot, Color.WHITE)
		_light(spot + Vector2(0, 6), 120.0)
	for stump: Array in layout.stumps:
		_put(load(ART % "stump"), Vector2(stump[0], stump[1]) * SIZE, Color.WHITE)
	_plant_feet()
	_plant_meadows()
	_add_ring()
	_add_ground()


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
	var mids := pictures("mid", 9)
	var pebbles := pictures("pebble", 8)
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
		if before_ground:
			_put(mids[_rng.randi_range(3, 8)] if _rng.randf() < 0.75 else mids[0], spot + Vector2(0, 14), tint)
			_put(pebbles.pick_random(), spot + Vector2(_rng.randf_range(-16, 16), 18), tint)
			continue
		var near := placed.any(func(other: Vector2) -> bool: return absf(other.x - spot.x) < 44.0 and absf(other.y - spot.y) < 26.0)
		if near:
			_put(mids[_rng.randi() % mids.size()], spot + Vector2(0, 12), tint)
			continue
		placed.append(spot)
		_put(talls[_rng.randi() % 3] if _rng.randf() < 0.16 else rocks[_rng.randi() % rocks.size()], spot + Vector2(0, 12), tint)


## The front of high ground: two rows of stacked stone, with a loose edge on top.
func _pile_rims() -> void:
	var rocks := pictures("rock", 6)
	var mids := pictures("mid", 9)
	for cell in rims:
		var spot := _around(cell, 3.0)
		if rims.has(cell + Vector2i.UP) and rims.has(cell + Vector2i.LEFT) or not rims.has(cell + Vector2i.DOWN) and cell.x % 2 == 0:
			_put(rocks[2 + _rng.randi() % 4], spot + Vector2(0, 12), Color(0.9, 0.93, 1.0))
		else:
			_put(mids[_rng.randi() % mids.size()], spot + Vector2(0, 10), Color(0.8, 0.85, 0.95))
	if not stairs.is_empty():
		var from := Vector2(INF, INF)
		var to := -Vector2.INF
		for cell in stairs:
			from = from.min(Vector2(cell) - Vector2.ONE * 0.5)
			to = to.max(Vector2(cell) + Vector2.ONE * 0.5)
		_flat.append([load(ART % "stairs"), Rect2(from * SIZE, (to - from) * SIZE), false, Color.WHITE])


func _is_open(cell: Vector2i) -> bool:
	return _ground.has(cell) and not rims.has(cell) and not stairs.has(cell) and not _taken.has(cell)


## Small things where the ground meets stone, in groups: a stretch of mushrooms, then one of ferns.
func _plant_feet() -> void:
	var shrooms := pictures("shroom", 10)
	var ferns := pictures("fern", 10)
	var pebbles := pictures("pebble", 8)
	var cabbages := pictures("cabbage", 3)
	for cell in _ground:
		if not _is_open(cell) or _is_doorway(cell) or absi(cell.x) == HALF.x:
			continue
		for side in SIDES:
			var stone := cell + side
			if _is_open(stone) or stairs.has(stone) or _taken.has(stone) or _is_doorway(stone):
				continue
			var base := Vector2(cell) * SIZE + Vector2(side) * 13.0
			var kind := _noise.get_noise_2d(cell.x * 1.7, cell.y * 1.7)
			for i in _rng.randi_range(1, 3):
				var spot := base + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-5, 5))
				if side == Vector2i.UP:
					spot.y += 4.0
				if _rng.randf() < 0.45:
					_flat_on(pebbles.pick_random(), spot, Color(0.85, 0.88, 0.95))
				elif kind > 0.12:
					var tall := _rng.randi_range(0, 3) if side != Vector2i.DOWN and _rng.randf() < 0.3 else _rng.randi_range(4, 9)
					_put(shrooms[tall], spot, Color.WHITE)
					if _rng.randf() < 0.45:
						_light(spot, _rng.randf_range(44, 80))
				elif kind > -0.22:
					_put(ferns.pick_random(), spot, Color.WHITE)
				else:
					_put(cabbages.pick_random(), spot, Color.WHITE)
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
		if not _is_open(cell) or Vector2(cell).length() < 4.5:
			continue
		var thick := _noise.get_noise_2d(cell.x + 50, cell.y * 1.3) - 0.14
		if thick <= 0.0:
			continue
		for i in ceili(minf(thick * 20.0, 4.0)):
			_flat_on(tufts.pick_random(), _around(cell, 17.0), Color(0.8, 0.9, 0.86))


func _light(spot: Vector2, radius: float) -> void:
	if _lights.size() < MOST_LIGHTS:
		_lights.append(Vector3(spot.x, spot.y, radius))


## The Mycelium breaks through in the middle. Its threads go to the nearest walls and into them.
func _add_ring() -> void:
	_lights.push_front(Vector3(0, 0, 130))
	for i in 26:
		var angle := TAU * i / 26.0 + _rng.randf_range(-0.1, 0.1)
		var spot := Vector2.from_angle(angle) * Vector2(46, 36)
		var line := PackedVector2Array([spot])
		var length := _rng.randi_range(12, 34) if i % 3 else 90
		for step in length:
			angle += _rng.randf_range(-0.34, 0.34)
			angle = lerp_angle(angle, TAU * i / 26.0, 0.12)
			spot += Vector2.from_angle(angle) * 7.0
			line.append(spot)
			var cell := Vector2i((spot / SIZE).round())
			if not _is_open(cell):
				break
		_threads.append(line)


func _add_ground() -> void:
	var image := Image.create_empty(HALF.x * 2 + 1, HALF.y * 2 + 1, false, Image.FORMAT_RGB8)
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			var cell := Vector2i(x, y)
			var up := 1.0 if high.has(cell) else 0.0
			image.set_pixelv(cell + HALF, Color(1.0 if _ground.has(cell) else 0.0, up, 1.0 if rims.has(cell) else 0.0))
	var material_ := ShaderMaterial.new()
	material_.shader = GROUND
	material_.set_shader_parameter("cells", ImageTexture.create_from_image(image))
	material_.set_shader_parameter("soft", ImageTexture.create_from_image(image))
	material_.set_shader_parameter("room", PIXELS)
	var spots := PackedVector3Array(_lights)
	material_.set_shader_parameter("light_count", spots.size())
	spots.resize(MOST_LIGHTS)
	material_.set_shader_parameter("lights", spots)
	var dark := ColorRect.new()  # what is behind the rocks
	dark.color = Color(0.024, 0.027, 0.063)
	dark.size = PIXELS + Vector2.ONE * SIZE * MARGIN * 2
	dark.position = -dark.size / 2.0
	dark.z_index = -1
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	var ground := ColorRect.new()
	ground.material = material_
	ground.size = PIXELS
	ground.position = -PIXELS / 2.0
	ground.show_behind_parent = true
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for thing in _flat:
		var box: Rect2 = thing[1]
		if thing[2]:
			box.size.x *= -1.0
		draw_texture_rect(thing[0], box, false, thing[3])
	for i in _threads.size():
		var line := _threads[i]
		for at in range(line.size() - 1):
			# Light runs through them, from the walls to the ring.
			var beat := fposmod(at * 0.09 + _time * 0.55 + i * 0.37, 1.0)
			var glow := maxf(0.0, 1.0 - absf(beat - 0.5) * 7.0)
			var thin := 1.0 - float(at) / line.size()
			draw_line(line[at].round(), line[at + 1].round(), Color(THREAD.lerp(Color(0.3, 0.95, 1.0), glow), 0.3 + 0.35 * thin + 0.35 * glow), 2.0 if thin > 0.55 else 1.0)
	var pulse := 0.92 + 0.08 * sin(_time * 2.4)
	draw_texture(_ring, (-_ring.get_size() / 2.0).round(), Color(pulse, pulse, 1.0))


func show_way_out() -> void:
	pass


func set_doors(open: bool) -> void:
	_open = open
