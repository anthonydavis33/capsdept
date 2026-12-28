extends "res://scripts/game/bench_game.gd"
## Drink: hold to pour. Half of the foam turns into drink once it settles, so you let go before the line.

const WIDE := 150.0
const TALL := 270.0
const FLOOR := 400.0
const FOAM := Color(1.0, 0.96, 0.86)
const LEAST := 0.05  # less than this was only a slip

var glasses: Array[Dictionary] = []  # {"item", "goal", "flow", "drink", "foam", "end": its score spot}
var pouring := false
var settling := -1.0  # seconds since you let go, or -1
var _waited := 0.0


func _begin() -> void:
	rules = Data.benches.games.tap
	steps = int(rules.glasses)
	for i in steps:
		glasses.append({"item": item(i), "goal": rng.randf_range(rules.goal[0], rules.goal[1]), "flow": rng.randf_range(rules.flow[0], rules.flow[1]), "drink": 0.0, "foam": 0.0})


## How full it will be if you let go now.
func will_be(glass: Dictionary) -> float:
	return glass.drink + glass.foam * 0.5


func _play(delta: float, pressed: bool, released: bool) -> void:
	if is_over():
		return
	var glass := glasses[scores.size()]
	if settling >= 0.0:
		var gone := minf(delta / rules.settle, 1.0 - settling / rules.settle)
		settling += delta
		glass.drink += glass.poured_foam * 0.5 * maxf(gone, 0.0)
		glass.foam = maxf(glass.foam - glass.poured_foam * maxf(gone, 0.0), 0.0)
		if settling >= rules.settle:
			_judge(closeness(glass.drink - glass.goal), "Too little" if glass.drink < glass.goal else "Too much")
		return
	_waited += delta
	if pressed:
		pouring = true
	if released and pouring:
		pouring = false
		if glass.drink > LEAST:
			_settle(glass)
	if pouring:
		glass.drink += glass.flow * delta
		glass.foam += glass.flow * rules.foam * delta
		if glass.drink + glass.foam > 1.0:
			pouring = false
			_judge(0.0, "Spilled")
	elif settling < 0.0 and _waited > rules.wait:
		if glass.drink > LEAST:
			_settle(glass)
		else:
			_judge(0.0, "Too slow")


func _settle(glass: Dictionary) -> void:
	glass.poured_foam = glass.foam
	settling = 0.0


func _judge(score: float, missed: String) -> void:
	add_score(score, Vector2(_glass_x(scores.size()), 92), missed)
	settling = -1.0
	_waited = 0.0


func _glass_x(index: int) -> float:
	return SIZE.x / 2.0 + (index - (steps - 1) / 2.0) * 290.0


func _paint() -> void:
	draw_box(Rect2(60, FLOOR + 4, SIZE.x - 120, 26), WOOD)
	for i in glasses.size():
		var glass := glasses[i]
		var x := _glass_x(i)
		var color := Color(str(Data.ingredient_of(glass.item).color))
		var box := Rect2(x - WIDE / 2.0, FLOOR - TALL, WIDE, TALL)
		var is_now: bool = i == scores.size()
		if is_now:
			_draw_tap(Vector2(x, FLOOR - TALL - 30))
			if pouring:
				draw_rect(Rect2(x - 7, box.position.y - 14, 14, TALL * (1.0 - glass.drink) + 14), color.lightened(0.15))
		draw_rect(box, Color(1, 1, 1, 0.07))
		draw_rect(Rect2(box.position.x, FLOOR - TALL * glass.drink, WIDE, TALL * glass.drink), color)
		draw_rect(Rect2(box.position.x, FLOOR - TALL * (glass.drink + glass.foam), WIDE, TALL * glass.foam), FOAM)
		for side: float in [box.position.x - 6, box.end.x]:
			draw_rect(Rect2(side, box.position.y, 6, TALL), Color(0.8, 0.9, 1.0, 0.55 if i <= scores.size() else 0.25))
		var line: float = FLOOR - TALL * glass.goal
		draw_rect(Rect2(box.position.x - 16, line - 2, WIDE + 32, 4), Color(GOLD, 1.0 if i <= scores.size() else 0.4))
		draw_item(glass.item, Vector2(x, FLOOR - 36), 48)


func _draw_tap(spot: Vector2) -> void:
	draw_rect(Rect2(spot + Vector2(-12, -8), Vector2(24, 26)), EDGE)
	draw_rect(Rect2(spot + Vector2(-9, -8), Vector2(18, 23)), GOLD.darkened(0.25))
	draw_rect(Rect2(spot + Vector2(-26, -26), Vector2(52, 20)), EDGE)
	draw_rect(Rect2(spot + Vector2(-23, -23), Vector2(46, 14)), GOLD.darkened(0.1))
	draw_rect(Rect2(spot + Vector2(-5 + (16 if pouring else 0), -52), Vector2(10, 30)), DARK_WOOD.lightened(0.1))
