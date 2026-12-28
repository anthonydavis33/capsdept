extends Node2D
## Scraps of paper on the floor. A few of them in front of a door say that a torn page is behind it.
## All over the room in there, until its guardian is gone and they fly back together.

const PAPER: Array[Color] = [Color("f4e2b8"), Color("e8d2a0"), Color("d9bf8a")]
const EDGE := Color(0.23, 0.13, 0.1, 0.55)
const INK := Color(0.45, 0.28, 0.2, 0.8)
const GATHER_SECONDS := 0.9
const FEW := 11
const MANY := 80
const DARK := Color(0.1, 0.07, 0.2, 0.55)  # ink over everything
const SPILLS := 9
const ROOM := Rect2(-624, -336, 1248, 672)

var _spots: Array[Vector2] = []
var _turns: Array[float] = []
var _sizes: Array[Vector2] = []
var _gathering := -1.0
var _is_dark := false
var _spills: Array[Vector2] = []


## In front of one door.
func by_door(spot: Vector2, side: Vector2i, rng: RandomNumberGenerator) -> void:
	for i in FEW:
		_add(spot - Vector2(side) * rng.randf_range(10.0, 60.0) + Vector2(side).orthogonal() * rng.randf_range(-34.0, 34.0), rng)


## Anywhere on these.
func all_over(spots: Array[Vector2], rng: RandomNumberGenerator) -> void:
	_is_dark = true
	for i in SPILLS:
		_spills.append(spots[rng.randi() % spots.size()])
	for i in MANY:
		_add(spots[rng.randi() % spots.size()] + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)), rng)


func _add(spot: Vector2, rng: RandomNumberGenerator) -> void:
	_spots.append(spot)
	_turns.append(rng.randf() * TAU)
	_sizes.append(Vector2(rng.randf_range(5.5, 11.0), rng.randf_range(4.5, 8.5)))


func _ready() -> void:
	z_index = -2
	queue_redraw()


## They all fly to where the page is.
func gather(spot: Vector2) -> void:
	_gathering = 0.0
	for i in _spots.size():
		_spots[i] -= spot
	for i in _spills.size():
		_spills[i] -= spot
	position = spot


func _process(delta: float) -> void:
	if _gathering < 0.0:
		return
	_gathering += delta
	queue_redraw()
	if _gathering >= GATHER_SECONDS:
		queue_free()


func _draw() -> void:
	var share := clampf(_gathering / GATHER_SECONDS, 0.0, 1.0)
	if _is_dark:
		draw_rect(Rect2(ROOM.position - position, ROOM.size), Color(DARK, DARK.a * (1.0 - share)))
		for i in _spills.size():
			for blob in 6:
				var way := Vector2.from_angle(blob * 2.4 + i) * (6.0 * blob)
				draw_circle(_spills[i] + way * Vector2(1.6, 0.8), 19.0 - 2.4 * blob, Color(0.05, 0.03, 0.12, 0.75 * (1.0 - share)))
	for i in _spots.size():
		var spot := (_spots[i] * (1.0 - share * share * share)).rotated(share * share * 1.8)
		var half := _sizes[i]
		draw_set_transform(spot, _turns[i] + share * 9.0)
		draw_colored_polygon([Vector2(-half.x, -half.y), Vector2(half.x * 0.7, -half.y), Vector2(half.x, half.y * 0.6), Vector2(half.x * 0.1, half.y * 0.75), Vector2(-half.x * 0.8, half.y)], PAPER[i % 3])
		draw_line(Vector2(-half.x * 0.8, half.y), Vector2(half.x, half.y * 0.6), EDGE, 1.5)
		if half.x > 7.0:
			draw_line(Vector2(-half.x * 0.6, -half.y * 0.2), Vector2(half.x * 0.5, -half.y * 0.2), INK, 1.0)
	draw_set_transform(Vector2.ZERO)
