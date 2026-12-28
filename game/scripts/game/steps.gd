extends Node2D
## What a room of the first night teaches, on its floor: one thing at a time, which makes way for the
## next once you've done it. The steps are in opening.json. A step is done when its `until` is true
## (see _is_met), and its `arrow` points at a door ("left", "right") or at the way out ("ring").

const Data := preload("res://scripts/core/data.gd")
const Pad := preload("res://scripts/game/pad.gd")
const Player := preload("res://scripts/game/player.gd")
const Pickup := preload("res://scripts/game/pickup.gd")
const TornPage := preload("res://scripts/game/torn_page.gd")
const KEYS := {
	"move_up": ["W", Vector2(0, -34)], "move_left": ["A", Vector2(-34, 0)],
	"move_down": ["S", Vector2.ZERO], "move_right": ["D", Vector2(34, 0)],
}
const KEY_SIZE := 30.0
const FONT_SIZE := 20
const LINE := 28.0
const COLOR := Color(1.0, 0.97, 0.9)
const DONE_COLOR := Color(1.0, 0.78, 0.35)
const DARK := Color(0.1, 0.06, 0.05, 0.85)
const LINGER := 0.4  # seconds a step stays after it's done

var steps: Array = []
var room: Node2D
var current := 0
var _is_done := false
var _linger := LINGER
var _pressed: Array[String] = []
var _had_company := false
var _time := 0.0


func _ready() -> void:
	z_index = -1
	texture_filter = TEXTURE_FILTER_LINEAR
	process_mode = PROCESS_MODE_ALWAYS  # the map may stop everything else


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if room.player == null:
		return
	if room.info.cleared:
		# Whatever was left to learn about these enemies, they're gone.
		for i in range(steps.size() - 1, current - 1, -1):
			if steps[i].get("until", "") == "cleared":
				_show_step(i + 1)
				break
	if not steps[current].has("until"):
		return
	_is_done = _is_done or _is_met(steps[current].until)
	if _is_done:
		_linger -= delta
		if _linger <= 0.0:
			_show_step(current + 1)


func _show_step(index: int) -> void:
	current = index
	_is_done = false
	_linger = LINGER


func _is_met(what: String) -> bool:
	var player: Player = room.player
	match what:
		"walk":
			for action: String in KEYS:
				if Input.is_action_pressed(action) and action not in _pressed:
					_pressed.append(action)
			room.run.has_walked = room.run.has_walked or _pressed.size() == KEYS.size() or (Pad.used and not _pressed.is_empty())
			return room.run.has_walked
		"hit":
			return room.enemies.any(func(enemy: Node2D) -> bool: return enemy.vitals.health < enemy.vitals.max_health)
		"weak":
			return room.enemies.any(func(enemy: Node2D) -> bool: return enemy.is_weak())
		"secondary":
			return Input.is_action_pressed("secondary")
		"past":
			return player.global_position.x < room.global_position.x + (steps[current].x_past as float) * Data.TILE_PIXELS
		"alone":  # she had sprouts, and they're gone
			_had_company = _had_company or room.enemies.size() > 1
			return _had_company and room.enemies.size() == 1
		"picked_up":
			return not room.get_children().any(func(node: Node) -> bool: return node is Pickup or node is TornPage)
		"map":
			return Input.is_action_pressed("map")
		"way_out":
			return room.is_at_way_out()
	return false  # "cleared" is asked above


func _draw() -> void:
	var step: Dictionary = steps[current]
	var middle := Vector2(step.x, step.y) * Data.TILE_PIXELS
	if step.has("text"):
		_write(Pad.words(step.text), middle)
	elif Pad.used:
		_write(Pad.words("{walk}  walk"), middle)
	else:
		_draw_keys(middle)
	var push := Vector2(6.0 * sin(_time * 5.0), 0)
	match step.get("arrow", ""):
		"left":
			_arrow(Vector2(1.0 - Data.ROOM_HALF.x, 0) * Data.TILE_PIXELS + push, 0.0)
		"right":
			_arrow(Vector2(Data.ROOM_HALF.x - 1.0, 0) * Data.TILE_PIXELS + push, PI)
		"ring":
			_arrow(Vector2(0, -24.0 + push.x), -PI / 2.0)


func _draw_keys(middle: Vector2) -> void:
	for action: String in KEYS:
		var color := DONE_COLOR if action in _pressed else COLOR
		var spot: Vector2 = middle + KEYS[action][1]
		var box := Rect2(spot - Vector2.ONE * KEY_SIZE / 2.0, Vector2.ONE * KEY_SIZE)
		draw_rect(box, DARK)
		draw_rect(box, color, false, 2.0)
		_write(KEYS[action][0], spot, color)
	_write("walk", middle + Vector2(0, 36))


## Turns golden for a moment once it's done.
func _write(text: String, middle: Vector2, color: Color = DONE_COLOR if _is_done else COLOR) -> void:
	var font := ThemeDB.fallback_font
	var lines := text.split("\n")
	for i in lines.size():
		var spot := middle + Vector2(-400.0, (i - (lines.size() - 1) / 2.0) * LINE + FONT_SIZE * 0.35)
		draw_string_outline(font, spot, lines[i], HORIZONTAL_ALIGNMENT_CENTER, 800.0, FONT_SIZE, 6, DARK)
		draw_string(font, spot, lines[i], HORIZONTAL_ALIGNMENT_CENTER, 800.0, FONT_SIZE, color)


## Points left, unless it's turned.
func _arrow(tip: Vector2, turn: float) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in [Vector2(0, 0), Vector2(26, -22), Vector2(26, -8), Vector2(58, -8), Vector2(58, 8), Vector2(26, 8), Vector2(26, 22)]:
		points.append(tip + point.rotated(turn))
	draw_colored_polygon(points, DONE_COLOR)
	points.append(points[0])
	draw_polyline(points, DARK, 2.0)
