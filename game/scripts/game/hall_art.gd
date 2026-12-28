extends "res://scripts/game/room_art.gd"
## The Critic's dining hall. There is only one, so everything has its own place. The wall behind him is
## high, with moonlight falling in, and what he has eaten so far is piled up along the other three.
## The middle stays empty for the fight.

const FLOOR_SHADER := preload("res://art/hall/hall.gdshader")
const WALL_ART := preload("res://art/hall/wall.png")
const SCREEN := Vector2(1312, 736)  # a bit more than you see
const FLOOR_BOX := Rect2(-17.5 * SIZE, -7.5 * SIZE, 35 * SIZE, 17 * SIZE)  # its walls are thicker than elsewhere
const WALL_FOOT := -240.0  # where the floor starts, below the wall
const CALM := Color(0.8, 0.76, 0.84)  # over what stands around, so it never looks like an enemy
const DIM := Color(0.6, 0.56, 0.68)  # over what is furthest outside
const WINDOWS := [214.0, 504.0]  # from the middle, on both sides
const FIRES := [346.0]
const HANGING := [  # picture, x, and how far its foot is above the floor
	["drape", 0, 2], ["window", -214, 0], ["window", 214, 0], ["fireplace", -346, 0], ["fireplace", 346, 0], ["portrait_2", -424, 48], ["portrait_1", 424, 48],
	["window", -504, 0], ["window", 504, 0], ["portrait_1", -590, 48], ["portrait_3", 596, 52],
	["pillar", -144, -4], ["pillar", 144, -4], ["pillar", -284, -4], ["pillar", 284, -4], ["pillar", -550, -4], ["pillar", 550, -4]]
const STANDING := [  # picture, x, and y of its foot
	["plates_3", -424, -228], ["cloches", 424, -228], ["armor", -604, -196], ["armor", 604, -196],
	["chairs", -608, -112], ["plates_2", -612, -34], ["candelabra", -582, -16], ["bottles", -604, 36], ["plates_1", -616, 96], ["plates_3", -590, 104], ["feast", -612, 172], ["trolley", -600, 232], ["cabinet", -624, 318], ["chairs", -596, 324],
	["plates_1", 588, -128], ["feast", 616, -112], ["chandelier", 606, -34], ["plates_2", 612, 46], ["cloches", 594, 72], ["table", 606, 142], ["candelabra", 580, 162], ["bust", 606, 236], ["plates_1", 624, 318], ["plates_2", 600, 330],
	["cloches", -508, 352], ["bottles", -430, 354], ["plates_3", -356, 354], ["chair", -290, 352], ["plates_3", -226, 358], ["cloches", -152, 358],
	["plates_3", 146, 356], ["bottles", 222, 356], ["chair", 298, 352], ["cloches", 372, 356], ["plates_3", 446, 354], ["chandelier", 520, 362]]
const LIGHTS := [[-582, -10, 105], [580, 168, 105], [606, -34, 110], [606, 146, 90], [520, 344, 100]]  # x, y and radius
const BITS: Array[int] = [2, 3, 4, 5, 3, 5, 7]
const BITS_AROUND := 26

var _bits_at: Array[Array] = []
var _hung: Array[Texture2D] = []


func build(tiles: TileMapLayer) -> void:
	z_index = tiles.z_index
	tiles.self_modulate.a = 0.0
	for cell in tiles.get_used_cells():
		if tiles.get_cell_atlas_coords(cell) == WALL:
			_walls[cell] = true
	var lights := PackedVector3Array()
	for light: Array in LIGHTS:
		lights.append(Vector3(light[0], light[1], light[2]))
	var ground := ColorRect.new()
	ground.material = ShaderMaterial.new()
	ground.material.shader = FLOOR_SHADER
	ground.material.set_shader_parameter("screen", SCREEN)
	ground.material.set_shader_parameter("lights", lights)
	ground.material.set_shader_parameter("windows", PackedFloat32Array([-WINDOWS[1], -WINDOWS[0], WINDOWS[0], WINDOWS[1]]))
	ground.material.set_shader_parameter("fires", PackedFloat32Array([-FIRES[0], FIRES[0]]))
	ground.size = SCREEN
	ground.position = -SCREEN / 2.0
	ground.show_behind_parent = true
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	for thing: Array in HANGING:
		_hung.append(_art(thing[0]))
	for thing: Array in STANDING:
		_place(thing[0], Vector2(thing[1], thing[2]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in BITS_AROUND:  # crumbs along the edges, where he dropped them
		var side := -1.0 if i % 2 == 0 else 1.0
		var spot := Vector2(side * (556.0 - absf(rng.randfn(0.0, 34.0))), rng.randf_range(-190, 296))
		if i % 3 == 0:
			spot = Vector2(side * rng.randf_range(150, 540), 302.0 - absf(rng.randfn(0.0, 16.0)))
		_bits_at.append([_art("bit_%d" % BITS[rng.randi() % BITS.size()]), spot.round()])


static func _art(id: String) -> Texture2D:
	return load("res://art/hall/%s.png" % id)


func _place(id: String, foot: Vector2) -> void:
	var picture := _art(id)
	var sprite := Sprite2D.new()
	sprite.texture = picture
	sprite.flip_h = foot.x > 0.0
	sprite.position = foot
	sprite.offset = Vector2(0, -floorf(picture.get_height() / 2.0))
	sprite.modulate = DIM if absf(foot.x) > 606.0 else CALM
	props.append(sprite)
	var width := picture.get_width() * 1.15
	_shadows.append(Rect2(foot + Vector2(-width / 2.0, -width * 0.28), Vector2(width, width * 0.42)))


func _draw() -> void:
	var tile := WALL_ART.get_size()
	var x := -tile.x * 11.0
	while x < SCREEN.x / 2.0:
		draw_texture(WALL_ART, Vector2(x, WALL_FOOT - tile.y))
		x += tile.x
	for i in HANGING.size():
		var thing: Array = HANGING[i]
		var picture := _hung[i]
		var size := picture.get_size()
		var corner := Vector2(thing[1] - floorf(size.x / 2.0), WALL_FOOT - thing[2] - size.y)
		if thing[0] != "window" and thing[2] > 4:
			draw_rect(Rect2(corner + Vector2(3, 5), size), Color(0, 0, 0, 0.35))
		draw_texture(picture, corner, CALM if thing[0] == "drape" else Color(0.92, 0.9, 0.95))
	_fade(Rect2(-SCREEN.x / 2.0, WALL_FOOT, SCREEN.x, 22), WALL_SHADOW, Color(WALL_SHADOW, 0.0), true)
	for bit in _bits_at:
		draw_texture(bit[0], bit[1] - bit[0].get_size() / 2.0, Color(0.62, 0.58, 0.68))
	for shadow in _shadows:
		draw_texture_rect(SHADOW, shadow, false, PROP_SHADOW)
