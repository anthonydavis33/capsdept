extends "res://scripts/game/usable.gd"
## The fungus the whole dungeon grows out of, under the kitchen floor. Asleep until the Critic is
## beaten. Then it takes Spores.

const LIGHT := preload("res://art/effects/light.png")
const GLOW := Color(0.35, 0.75, 1.0)
const ASLEEP := Color(0.45, 0.45, 0.5)
const DOOR := Vector2(-448, 0)  # the way into the dungeon, in the room
const BIG_DOOR := Vector2(0, -224)
const RED := Color(1.0, 0.4, 0.45)
const BEADS := 9

signal opened

var _time := 0.0


func prompt() -> String:
	if not run.is_mycelium_awake():
		return "E: look at the mushrooms"
	return "E: the Mycelium (%s)" % ("a Spore is planted" if not run.planted.is_empty() or not run.planted_boss.is_empty() else "%d Spore%s" % [run.spores.size(), "" if run.spores.size() == 1 else "s"])


func use() -> String:
	if not run.is_mycelium_awake():
		return "Their roots go deep under the kitchen. They're fast asleep."
	opened.emit()
	return ""


func _process(delta: float) -> void:
	_time += delta
	$Sprite.modulate = Color.WHITE if run.is_mycelium_awake() else ASLEEP
	queue_redraw()


## A planted Spore glows all the way to its door.
func _draw() -> void:
	if run == null or not run.is_mycelium_awake():
		return
	var glow := 46.0 + 3.0 * sin(_time * 2.0)
	draw_texture_rect(LIGHT, Rect2(-glow, 8.0 - glow, glow * 2.0, glow * 2.0), false, Color(GLOW, 0.8))
	if not run.planted.is_empty():
		_draw_way(DOOR - position, GLOW)
	if not run.planted_boss.is_empty():
		_draw_way(BIG_DOOR - position, RED)


func _draw_way(way: Vector2, color: Color) -> void:
	for i in BEADS:
		var share := fmod(_time * 0.25 + float(i) / BEADS, 1.0)
		var spot := way * share + way.orthogonal().normalized() * 9.0 * sin(share * 14.0)
		draw_circle(spot + Vector2(0, 10), 3.0, Color(color, 0.75 * sin(share * PI)))
