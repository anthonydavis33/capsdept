extends Control
## Rooms you've been in, and the doors you haven't taken yet. Safe rooms always show, but not the
## way there. Rooms take the colour of their biome once you've been in one. Rooms with enemies have a
## red dot, and so does one with a torn page until you were in it. Elite rooms and minibosses have a red frame, and a miniboss a skull too. The small one stays
## centred on you and points at safe rooms that don't fit. The big one shows everything.

const Data := preload("res://scripts/core/data.gd")
const Pad := preload("res://scripts/game/pad.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const PLAIN := Color(0.45, 0.43, 0.5)
const ELITE := Color(0.9, 0.15, 0.25)
const SAFE := Color(0.97, 0.84, 0.29)
const KITCHEN := Color(0.85, 0.55, 0.3)
const YOU := Color(0.3, 0.75, 1.0)
const ENEMIES := Color(1.0, 0.25, 0.2)
const BACK := Color(0.05, 0.05, 0.07, 0.93)
const TEXT := Color(0.9, 0.9, 0.9)
const PAPER := Color(0.96, 0.87, 0.68)
const BONE := Color(0.95, 0.92, 0.82)
const LEGEND := [[YOU, "You"], [KITCHEN, "Kitchen"], [SAFE, "Safe room"], [ENEMIES, "Enemies"], [ELITE, "Dangerous"]]

@export var big := false

var plan: FloorPlan
var here: Vector2i
var _cell := Vector2(26, 18)


func show_floor(floor_plan: FloorPlan, cell: Vector2i) -> void:
	plan = floor_plan
	here = cell
	queue_redraw()


func is_seen(cell: Vector2i) -> bool:
	var room := plan.rooms[cell]
	if plan.has_mod("uncharted"):
		return cell == here
	return room.visited or room.kind == FloorPlan.Kind.SAFE or room.doors.any(func(side: Vector2i) -> bool: return plan.rooms[cell + side].visited)


## Whether the map should warn about this room.
func has_enemies(cell: Vector2i) -> bool:
	return is_seen(cell) and not plan.rooms[cell].cleared


func _draw() -> void:
	if plan == null:
		return
	var middle := Vector2(here)
	if big:
		draw_rect(Rect2(Vector2.ZERO, size), BACK)
		var area := Rect2(Vector2.ZERO, Vector2.ZERO)
		for cell in plan.rooms:
			if is_seen(cell):
				area = area.expand(Vector2(cell))
		middle = area.get_center()
		var fit := minf((size.x - 60.0) / (area.size.x + 1.0) / 1.45, (size.y - 110.0) / (area.size.y + 1.0))
		_cell = Vector2(1.45, 1.0) * minf(fit, 70.0)
		_draw_legend()
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(BACK, 0.6))
	for cell in plan.rooms:
		if is_seen(cell):
			_draw_room(cell, size / 2.0 + (Vector2(cell) - middle) * _cell - Vector2(0, 20.0 if big else 0.0))


func _draw_room(cell: Vector2i, spot: Vector2) -> void:
	var room := plan.rooms[cell]
	var box := Rect2(spot - _cell / 2.0, _cell).grow(-_cell.y * 0.11)
	if not Rect2(Vector2.ZERO, size).encloses(box):
		if room.kind == FloorPlan.Kind.SAFE:
			draw_circle(spot.clamp(Vector2.ONE * 5.0, size - Vector2.ONE * 5.0), 4.0, SAFE)
		return
	if room.visited:
		for side in room.doors:
			if is_seen(cell + side):
				var out := Vector2(side) * _cell / 2.0
				draw_line(spot + out * 0.7, spot + out * 1.25, PLAIN, _cell.y * 0.2)
	var color := PLAIN
	if room.kind == FloorPlan.Kind.SAFE:
		color = SAFE
	elif room.kind == FloorPlan.Kind.KITCHEN:
		color = KITCHEN
	elif room.visited and room.biome != "":
		color = Color(str(Data.biomes[room.biome].color))
	draw_rect(box, color if room.visited else BACK)
	draw_rect(box, ELITE if room.is_dangerous() else color, false, 2.0 if not room.is_dangerous() else maxf(_cell.y * 0.09, 2.0))
	if cell == here:
		draw_rect(box.grow(-_cell.y * 0.2), YOU)
	if room.kind in [FloorPlan.Kind.MINIBOSS, FloorPlan.Kind.BOSS]:
		_draw_skull(spot, _cell.y * 0.2)
	elif room.kind == FloorPlan.Kind.PAGE and room.visited:
		_draw_page(spot, _cell.y * 0.24)
	elif not room.cleared:
		draw_circle(spot, _cell.y * 0.17, ENEMIES)
	if room.stew != null and not room.stew.parts.is_empty():
		draw_circle(spot + Vector2(_cell.x * 0.27, 0), _cell.y * 0.12, Color.WHITE)  # something is simmering


## Where a torn page is, or was.
func _draw_page(spot: Vector2, half: float) -> void:
	draw_rect(Rect2(spot - Vector2(half * 0.8, half), Vector2(half * 1.6, half * 2.0)), PAPER)
	for i in 3:
		draw_line(spot + Vector2(-half * 0.5, half * (0.5 * i - 0.5)), spot + Vector2(half * 0.5, half * (0.5 * i - 0.5)), BACK, maxf(half * 0.16, 1.0))


func _draw_skull(spot: Vector2, radius: float) -> void:
	draw_circle(spot, radius, BONE)
	draw_rect(Rect2(spot + Vector2(-0.55, 0.5) * radius, Vector2(1.1, 0.9) * radius), BONE)
	for side: float in [-0.4, 0.4]:
		draw_circle(spot + Vector2(side, 0.1) * radius, radius * 0.25, BACK)


## Biomes you've found, by name.
func found_biomes() -> Array[String]:
	var found: Array[String] = []
	for biome: String in Data.biomes:
		if plan.biome_cells(biome).any(func(cell: Vector2i) -> bool: return plan.rooms[cell].visited):
			found.append(biome)
	return found


func _draw_legend() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(20, 30), Pad.words("Map   ({map} to close)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT)
	var x := 260.0
	for biome in found_biomes():
		draw_rect(Rect2(x, 16, 14, 14), Color(str(Data.biomes[biome].color)))
		draw_string(font, Vector2(x + 20, 29), Data.biomes[biome].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
		x += maxf(100.0, 36.0 + font.get_string_size(Data.biomes[biome].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	x = 20.0
	for entry: Array in LEGEND:
		draw_rect(Rect2(x, size.y - 30, 14, 14), entry[0])
		draw_string(font, Vector2(x + 20, size.y - 17), entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
		x += 32.0 + font.get_string_size(entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_circle(Vector2(x + 7, size.y - 23), 5.0, Color.WHITE)
	draw_string(font, Vector2(x + 20, size.y - 17), "Something is simmering", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
	x += 40.0 + font.get_string_size("Something is simmering", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_draw_skull(Vector2(x, size.y - 24), 6.0)
	draw_string(font, Vector2(x + 12, size.y - 17), "Miniboss", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
