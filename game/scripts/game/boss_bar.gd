extends Control
## The name and health of the miniboss you're fighting, or of both of them.

const Miniboss := preload("res://scripts/game/miniboss.gd")
const BACK := Color(0.05, 0.05, 0.07, 0.85)
const HEALTH := Color(0.8, 0.18, 0.25)
const GUARDED := Color(0.45, 0.38, 0.65)
const HALFWAY := Color(1.0, 1.0, 1.0, 0.5)
const GAP := 12.0

var boss: Miniboss  # the last one that came
var bosses: Array[Miniboss] = []


func show_boss(who: Miniboss) -> void:
	_forget_gone()
	boss = who
	bosses.append(who)


func _forget_gone() -> void:
	for i in range(bosses.size() - 1, -1, -1):
		if not is_instance_valid(bosses[i]) or bosses[i].is_queued_for_deletion() or not bosses[i].is_inside_tree():
			bosses.remove_at(i)


func _process(_delta: float) -> void:
	_forget_gone()
	visible = not bosses.is_empty()
	queue_redraw()


func _draw() -> void:
	var width := (size.x - GAP * (bosses.size() - 1)) / maxi(bosses.size(), 1)
	for i in bosses.size():
		if is_instance_valid(bosses[i]):
			_draw_bar(bosses[i], Rect2(i * (width + GAP), 0, width, size.y))


func _draw_bar(who: Miniboss, bar: Rect2) -> void:
	draw_rect(bar, BACK)
	var inside := bar.grow(-3.0)
	inside.size.x *= clampf(who.vitals.health / who.vitals.max_health, 0.0, 1.0)
	draw_rect(inside, GUARDED if who.vitals.protected else HEALTH)
	var middle := bar.get_center().x
	draw_line(Vector2(middle, 3), Vector2(middle, size.y - 3), HALFWAY, 2.0)
	var text: String = who.title() if bosses.size() == 1 else who._stats.name
	var font := get_theme_default_font()
	draw_string_outline(font, Vector2(bar.position.x, size.y - 6), text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 15, 5, Color.BLACK)
	draw_string(font, Vector2(bar.position.x, size.y - 6), text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 15)
