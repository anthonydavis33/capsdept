extends "res://scripts/game/bench_game.gd"
## Appetizer: ingredients slide past under a knife, some faster than others.

const KNIFE_X := 640.0
const Y := 270.0
const PIECE := 84.0
const CHOP_SECONDS := 0.16

var pieces: Array[Dictionary] = []  # {"item", "due", "speed", "cut": when, or -1, "missed"}
var _chop := 1.0


func _begin() -> void:
	rules = Data.benches.games.board
	steps = int(rules.pieces)
	var at: float = rules.first
	for i in steps:
		pieces.append({"item": item(i), "due": at, "speed": rng.randf_range(rules.speed[0], rules.speed[1]), "cut": -1.0, "missed": false})
		at += rules.gaps[rng.randi() % rules.gaps.size()]


func _play(delta: float, pressed: bool, _released: bool) -> void:
	_chop = minf(_chop + delta / CHOP_SECONDS, 1.0)
	var best := {}
	for piece in pieces:
		if piece.cut >= 0.0 or piece.missed:
			continue
		if time - piece.due > rules.reach:
			piece.missed = true
			add_score(0.0, Vector2(KNIFE_X, 130))
		elif best.is_empty() or absf(time - piece.due) < absf(time - best.due):
			best = piece
	if not pressed:
		return
	_chop = 0.0
	if not best.is_empty() and absf(time - best.due) <= rules.reach:
		best.cut = time
		add_score(closeness(time - best.due), Vector2(KNIFE_X, 130), "Off")


func _paint() -> void:
	draw_box(Rect2(40, Y + 34, SIZE.x - 80, 44), WOOD)
	for i in 8:
		draw_rect(Rect2(60 + i * 135.0, Y + 48 + (i % 3) * 8, 90, 3), DARK_WOOD)
	draw_rect(Rect2(KNIFE_X - 2, Y - 60, 4, 96), Color(GOLD, 0.5))
	for piece in pieces:
		var is_cut: bool = piece.cut >= 0.0
		var x: float = KNIFE_X + ((piece.cut if is_cut else time) - piece.due) * piece.speed
		if is_cut:
			x += (time - piece.cut) * 260.0
		if x < -PIECE or x > SIZE.x + PIECE:
			continue
		var picture := Data.icon(piece.item)
		var half := Vector2(picture.get_width() / 2.0, picture.get_height())
		var apart := minf((time - piece.cut) * 120.0, 16.0) if is_cut else 0.0
		for side: int in [0, 1]:
			draw_texture_rect_region(picture, Rect2(x - PIECE / 2.0 + side * PIECE / 2.0 + (side * 2 - 1) * apart, Y - PIECE / 2.0, PIECE / 2.0, PIECE), Rect2(Vector2(side * half.x, 0), half), Color(1, 1, 1, 0.4) if piece.missed else Color.WHITE)
	_draw_knife(Vector2(KNIFE_X, Y - 150.0 + 90.0 * sin(_chop * PI)))


func _draw_knife(spot: Vector2) -> void:
	draw_rect(Rect2(spot + Vector2(-9, -78), Vector2(18, 60)), EDGE)
	draw_rect(Rect2(spot + Vector2(-6, -75), Vector2(12, 57)), DARK_WOOD.lightened(0.1))
	draw_rect(Rect2(spot + Vector2(-8, -20), Vector2(16, 100)), EDGE)
	draw_rect(Rect2(spot + Vector2(-5, -17), Vector2(10, 94)), STEEL)
	draw_rect(Rect2(spot + Vector2(2, -17), Vector2(3, 94)), Color.WHITE)
