extends Node2D
## Something on the floor that does something to enemies who touch it: poison, acid, fire, butter,
## honey or a stink cloud. Never hurts the player.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const Effect := preload("res://scripts/game/effect.gd")
const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const LIGHT := preload("res://art/effects/light.png")
const PICTURES := {  # look -> its loop in effects.json, and how wide the thing in it is, in pixels
	"puddle": {"loop": "puddle", "art": preload("res://art/effects/puddle.png"), "width": 58.0, "foot": 0.5},
	"fire": {"loop": "fire_blue", "art": preload("res://art/effects/fire_blue.png"), "width": 36.0, "foot": 0.58},
	"whirl": {"loop": "whirl", "art": preload("res://art/effects/whirl.png"), "width": 100.0, "foot": 0.5},
}
const AREAS := {"fog": SwingMarker.FOG, "powder": SwingMarker.POWDER}
const FADE_SECONDS := 0.35
const GROW_SECONDS := 0.12
const PATCHES := "patches"

var touch: Callable  # (enemy)
var again := INF  # seconds before it does it to the same enemy again
var color := Color.WHITE
var radius := 20.0
var look := "puddle"  # or fire, whirl, fog, powder, or "" for nothing
var _area: SwingMarker
var _left: float
var _time := 0.0
var _touched: Dictionary[int, float] = {}  # enemy's instance id -> when


func setup(spot: Vector2, seconds: float, size: float, paint: Color, what: Callable = Callable()) -> void:
	position = spot
	_left = seconds + FADE_SECONDS
	radius = size
	color = paint
	touch = what
	z_index = -1


func _ready() -> void:
	add_to_group("shots")  # cleared along with them
	add_to_group(PATCHES)
	if AREAS.has(look):
		_area = SwingMarker.new()
		_area.style = AREAS[look]
		_area.color = color
		add_child(_area)


func fade() -> void:
	_left = minf(_left, FADE_SECONDS)


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	queue_redraw()
	if not touch.is_valid() or _left <= FADE_SECONDS:
		return
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(enemy.global_position) > radius or not enemy.collision_layer & Fighter.ENEMY_LAYER:
			continue
		var id := enemy.get_instance_id()
		if not enemy.vitals.is_dead() and _time - _touched.get(id, -INF) >= again:
			_touched[id] = _time
			touch.call(enemy)
			if is_queued_for_deletion():
				return


func _draw() -> void:
	var size := radius * minf(0.4 + 0.6 * _time / GROW_SECONDS, 1.0)
	var seen := clampf(_left / FADE_SECONDS, 0.0, 1.0)
	if _area != null:
		_area.radius = size
		_area.modulate.a = seen
		_area._material.set_shader_parameter("strength", seen)
		return
	if not PICTURES.has(look):
		return
	var shown: Dictionary = PICTURES[look]
	var part := Effect.loop_frame(shown.loop, shown.art, _time + absf(position.x + position.y) * 0.037)
	var there: Vector2 = part.size * size * 2.0 / shown.width
	var paint := Color(1, 1, 1, seen)
	if look == "puddle":
		paint = Color(color.lightened(0.2), minf(color.a * 1.6, 1.0) * seen)
	elif look == "fire":
		draw_texture_rect(LIGHT, Rect2(-Vector2.ONE * size * 1.3, Vector2.ONE * size * 2.6), false, Color(color, 0.5 * seen))
	draw_texture_rect_region(shown.art, Rect2(-there * Vector2(0.5, shown.foot), there), part, paint)
