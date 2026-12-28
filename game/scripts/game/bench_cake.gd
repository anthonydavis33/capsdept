extends "res://scripts/game/bench_game.gd"
## Dessert: layers swing over the cake, faster each time, and drop straight down.

const TALL := 42.0
const FLOOR := 408.0
const WIDE := 230.0
const HANG := 92.0

var layers: Array[Dictionary] = []  # on the cake: {"item", "x"}
var lost: Array[Dictionary] = []  # next to it: {"item", "x", "y"}
var falling := -1.0  # how far it has dropped, 0 to 1, or -1 while it swings
var x := 0.0
var _swing := 0.0
var _waited := 0.0
var _too_slow := false  # it dropped by itself, which is worth nothing


func _begin() -> void:
	rules = Data.benches.games.cake
	steps = int(rules.layers)
	_swing = rng.randf() * TAU


func below() -> float:
	return layers.back().x if not layers.is_empty() else SIZE.x / 2.0


func _play(delta: float, pressed: bool, _released: bool) -> void:
	for piece in lost:
		piece.y += 700.0 * delta
	if is_over():
		return
	if falling >= 0.0:
		falling += delta / rules.fall
		if falling >= 1.0:
			_land()
		return
	_waited += delta
	_swing += (rules.speed + rules.faster * scores.size()) * delta
	x = SIZE.x / 2.0 + sin(_swing) * rules.swing
	_too_slow = _waited > rules.wait
	if (pressed and _waited > 0.2) or _too_slow:
		falling = 0.0
		Feel.sound("throw", 0.9)


func _land() -> void:
	falling = -1.0
	_waited = 0.0
	var off := x - below()
	var what := item(scores.size())
	if absf(off) < rules.zero and not _too_slow:
		layers.append({"item": what, "x": x})
	else:
		lost.append({"item": what, "x": x, "y": _top()})
	add_score(0.0 if _too_slow else closeness(off), Vector2(x, _top() - 30), "Too slow" if _too_slow else "It fell off" if absf(off) >= rules.zero else "Crooked")


func _top() -> float:
	return FLOOR - TALL * layers.size()


func _paint() -> void:
	draw_box(Rect2(SIZE.x / 2.0 - 170, FLOOR, 340, 14), STEEL)
	draw_box(Rect2(SIZE.x / 2.0 - 30, FLOOR + 14, 60, 30), DARK_STEEL)
	for i in layers.size():
		_draw_layer(layers[i].item, Vector2(layers[i].x, FLOOR - TALL * i))
	for piece in lost:
		_draw_layer(piece.item, Vector2(piece.x, piece.y))
	if is_over():
		return
	draw_rect(Rect2(below() - 1, HANG, 2, _top() - HANG), Color(GOLD, 0.25))
	var y := lerpf(HANG, _top(), falling * falling) if falling >= 0.0 else HANG
	if falling < 0.0:
		draw_line(Vector2(SIZE.x / 2.0, -20), Vector2(x, HANG - TALL), STEEL, 4.0)
	_draw_layer(item(scores.size()), Vector2(x, y))


## Spot is the middle of its bottom.
func _draw_layer(what: String, spot: Vector2) -> void:
	var color := Color(str(Data.ingredient_of(what).color))
	draw_box(Rect2(spot + Vector2(-WIDE / 2.0, -TALL + 3), Vector2(WIDE, TALL - 6)), color.lerp(Color(0.85, 0.65, 0.42), 0.45))
	draw_rect(Rect2(spot + Vector2(-WIDE / 2.0, -TALL + 3), Vector2(WIDE, 10)), color.lightened(0.5))
	for i in 6:
		draw_rect(Rect2(spot + Vector2(-WIDE / 2.0 + 10 + i * 38.0, -TALL + 13), Vector2(18, 4 + (i * 5) % 9)), color.lightened(0.5))
	draw_item(what, spot + Vector2(0, -TALL / 2.0 + 1), 32)
