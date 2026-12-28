extends "res://scripts/game/bench_game.gd"
## Side: everything flies up out of the wok, and comes down somewhere else.

const Y := 340.0
const HEIGHT := 270.0
const PIECE := 60.0
const SIDE := 130.0

var pieces: Array[Dictionary] = []  # {"item", "due", "from", "to", "state": "", "caught" or "lost"}
var x := SIZE.x / 2.0
var _with_mouse := false
var _mouse := Vector2.ZERO


func _begin() -> void:
	rules = Data.benches.games.wok
	steps = int(rules.pieces)
	_mouse = get_viewport().get_mouse_position() if is_inside_tree() else Vector2.ZERO
	var from := SIZE.x / 2.0
	for i in steps:
		var to := from
		while absf(to - from) < rules.nearest:
			to = clampf(from + rng.randf_range(-rules.farthest, rules.farthest), SIDE, SIZE.x - SIDE)
		pieces.append({"item": item(i), "due": rules.first + rules.gap * i, "from": from, "to": to, "state": ""})
		from = to


## With whatever moved last: the mouse, or the keys that walk.
func _steer(delta: float) -> void:
	var way := Input.get_axis("move_left", "move_right")
	var mouse := get_viewport().get_mouse_position()
	if way != 0.0:
		_with_mouse = false
	elif mouse.distance_to(_mouse) > 2.0:
		_with_mouse = true
	_mouse = mouse
	var goal: float = x + way * rules.speed * delta
	if _with_mouse:
		goal = move_toward(x, get_local_mouse_position().x, rules.speed * delta)
	x = clampf(goal, SIDE, SIZE.x - SIDE)


func _play(delta: float, _pressed: bool, _released: bool) -> void:
	_steer(delta)
	for piece in pieces:
		if piece.state != "" or time < piece.due:
			continue
		var off: float = absf(x - piece.to)
		piece.state = "caught" if off <= rules.edge else "lost"
		add_score(0.0 if off > rules.edge else 1.0 - 0.5 * clampf((off - rules.full) / (rules.edge - rules.full), 0.0, 1.0), Vector2(piece.to, Y - 60), "Dropped")


func next_piece() -> Dictionary:
	for piece in pieces:
		if piece.state == "":
			return piece
	return {}


func _paint() -> void:
	draw_box(Rect2(30, Y + 52, SIZE.x - 60, 20), DARK_STEEL)
	var next := next_piece()
	if not next.is_empty() and time > next.due - rules.air:
		draw_rect(Rect2(next.to - rules.full, Y + 54, rules.full * 2.0, 6), GOLD)
	var caught := 0
	for piece in pieces:
		if piece.state == "caught":
			draw_item(piece.item, Vector2(x - 45 + caught % 4 * 30.0, Y - 8 - caught / 4 * 14.0), 42)
			caught += 1
	draw_set_transform(Vector2(x, Y))
	draw_line(Vector2(80, 10), Vector2(165, -14), EDGE, 18.0)
	draw_line(Vector2(80, 10), Vector2(162, -13), WOOD, 11.0)
	var bowl := PackedVector2Array([Vector2(-98, 0), Vector2(98, 0), Vector2(72, 34), Vector2(38, 48), Vector2(-38, 48), Vector2(-72, 34)])
	draw_colored_polygon(bowl, DARK_STEEL)
	draw_polyline(bowl + PackedVector2Array([bowl[0]]), EDGE, 4.0)
	draw_line(Vector2(-98, 0), Vector2(98, 0), STEEL, 6.0)
	draw_line(Vector2(-rules.full, 0), Vector2(rules.full, 0), GOLD, 4.0)
	draw_set_transform(Vector2.ZERO)
	for piece in pieces:
		var share: float = 1.0 + (time - piece.due) / rules.air
		if share < 0.0 or piece.state == "caught" or share > 1.6:
			continue
		var spot := Vector2(lerpf(piece.from, piece.to, minf(share, 1.0)), Y - HEIGHT * 4.0 * share * (1.0 - share))
		draw_set_transform(spot, share * 5.0)
		draw_item(piece.item, Vector2.ZERO, PIECE)
		draw_set_transform(Vector2.ZERO)
