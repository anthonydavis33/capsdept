extends "res://scripts/game/bench_game.gd"
## Main Dish: each piece sears at its own speed, and gets flipped twice. The spatula is always under
## the one that is ready next.

const FIRE := Color(1.0, 0.45, 0.15)
const RAW := Color(1.0, 0.78, 0.76)
const SEARED := Color(0.95, 0.72, 0.5)
const BURNT := Color(0.25, 0.2, 0.2)
const Y := 215.0
const PIECE := 108.0
const FLIP_SECONDS := 0.28

var pieces: Array[Dictionary] = []  # {"item", "x", "from", "due": [2 times], "side", "flip", "burnt"}


func _begin() -> void:
	rules = Data.benches.games.grill
	var count := int(rules.pieces)
	steps = count * 2
	for i in count:
		pieces.append({"item": item(i), "x": SIZE.x / 2.0 + (i - (count - 1) / 2.0) * 270.0, "from": 0.0, "due": [], "side": 0, "flip": 1.0, "burnt": false})
	var first := shuffled(count)
	var second := shuffled(count)
	if second[0] == first[-1]:  # that one would only just have been flipped
		second.reverse()
	var at: float = rules.first
	for i: int in first + second:
		pieces[i].due.append(at)
		at += rng.randf_range(rules.gap[0], rules.gap[1])


## The one to flip next, or {}.
func next_piece() -> Dictionary:
	var best := {}
	for piece in pieces:
		if piece.side < 2 and (best.is_empty() or piece.due[piece.side] < best.due[best.side]):
			best = piece
	return best


func _play(delta: float, pressed: bool, _released: bool) -> void:
	for piece in pieces:
		piece.flip = minf(piece.flip + delta / FLIP_SECONDS, 1.0)
	var piece := next_piece()
	if piece.is_empty():
		return
	var off: float = time - piece.due[piece.side]
	if off > rules.burnt:
		piece.burnt = true
		_flip(piece, 0.0, "Burnt")
	elif pressed and off > -rules.too_early:
		_flip(piece, closeness(off), "Raw" if off < 0.0 else "Burnt")
	elif pressed:
		say("Not yet", Vector2(piece.x, Y - 90), Color(1, 1, 1, 0.7))


func _flip(piece: Dictionary, score: float, missed: String) -> void:
	piece.side += 1
	piece.from = time
	piece.flip = 0.0
	add_score(score, Vector2(piece.x, Y - 90), missed)


## 1 is just right.
func heat(piece: Dictionary) -> float:
	return clampf((time - piece.from) / maxf(piece.due[piece.side] - piece.from, 0.1), 0.0, 1.4) if piece.side < 2 else 1.0


func _paint() -> void:
	draw_box(Rect2(70, 130, SIZE.x - 140, 200), Color(0.13, 0.09, 0.09))
	for i in 26:
		var tall := 10.0 + 7.0 * sin(time * 9.0 + i * 1.9)
		draw_rect(Rect2(90 + i * 38.0, 322.0 - tall, 22, tall), Color(FIRE, 0.55))
		draw_rect(Rect2(96 + i * 38.0, 322.0 - tall * 0.5, 10, tall * 0.5), GOLD)
	for i in 9:
		draw_rect(Rect2(74, 142 + i * 21.0, SIZE.x - 148, 5), DARK_STEEL)
	var now := next_piece()
	for piece in pieces:
		var hot := heat(piece)
		var spot := Vector2(piece.x, Y - 60.0 * sin(piece.flip * PI))
		if piece == now:
			_draw_spatula(Vector2(piece.x, Y))
		var tint := RAW.lerp(SEARED, minf(hot, 1.0)).lerp(BURNT, clampf((hot - 1.0) * 2.5, 0.0, 1.0))
		if piece.burnt:
			tint = tint.darkened(0.5)
		draw_set_transform(spot, 0.0, Vector2(maxf(absf(cos(piece.flip * PI)), 0.1), 1.0))
		draw_item(piece.item, Vector2.ZERO, PIECE, tint)
		draw_set_transform(Vector2.ZERO)
		if piece.side < 2:
			_draw_heat(Vector2(piece.x, 372), hot, piece == now)
		else:
			draw_string(get_theme_default_font(), Vector2(piece.x - 60, 384), "Done", HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color(1, 1, 1, 0.6))


## The gold part is where it's just right.
func _draw_heat(spot: Vector2, hot: float, is_next: bool) -> void:
	var wide := 170.0
	var box := Rect2(spot - Vector2(wide / 2.0, 11), Vector2(wide, 22))
	draw_rect(box.grow(3.0), GOLD if is_next else EDGE)
	draw_rect(box, DARK_STEEL.darkened(0.4))
	var one := wide / 1.4
	draw_rect(Rect2(box.position.x + one * 0.92, box.position.y, one * 0.16, 22), Color(GOLD, 0.9))
	draw_rect(Rect2(box.position.x + one * 1.08, box.position.y, wide - one * 1.08, 22), Color(0.6, 0.15, 0.12))
	draw_rect(Rect2(box.position.x + one * hot - 3.0, box.position.y - 6, 6, 34), Color.WHITE)


func _draw_spatula(spot: Vector2) -> void:
	draw_rect(Rect2(spot + Vector2(-9, 60), Vector2(18, 90)), EDGE)
	draw_rect(Rect2(spot + Vector2(-6, 60), Vector2(12, 87)), WOOD)
	draw_box(Rect2(spot + Vector2(-50, 40), Vector2(100, 24)), STEEL)
