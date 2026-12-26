extends Control
## The name and health of the miniboss you're fighting.

const Miniboss := preload("res://scripts/game/miniboss.gd")
const BACK := Color(0.05, 0.05, 0.07, 0.85)
const HEALTH := Color(0.8, 0.18, 0.25)
const HALFWAY := Color(1.0, 1.0, 1.0, 0.5)

var boss: Miniboss


func show_boss(who: Miniboss) -> void:
	boss = who


func _process(_delta: float) -> void:
	visible = is_instance_valid(boss) and boss.is_inside_tree()
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(boss):
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var inside := Rect2(Vector2.ZERO, size).grow(-3.0)
	inside.size.x *= clampf(boss.vitals.health / boss.vitals.max_health, 0.0, 1.0)
	draw_rect(inside, HEALTH)
	draw_line(Vector2(size.x / 2.0, 3), Vector2(size.x / 2.0, size.y - 3), HALFWAY, 2.0)
	var font := get_theme_default_font()
	draw_string_outline(font, Vector2(0, size.y - 6), boss.title(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 5, Color.BLACK)
	draw_string(font, Vector2(0, size.y - 6), boss.title(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15)
