extends Node2D
## A blob of frosting from your own food. Walk over it to get some health back.

const Feel := preload("res://scripts/game/feel.gd")
const ART := preload("res://art/effects/treat.png")
const LIGHT := preload("res://art/effects/light.png")
const GLOW := Color(1.0, 0.6, 0.8, 0.6)
const GREEN := Color(0.35, 0.95, 0.45)
const REACH := 26.0
const FADE_SECONDS := 0.4

var _player: Node2D
var _heals: float
var _left: float
var _wait: float  # stays around this long after it's eaten, so there's never another too soon
var _eaten := false
var _time := 0.0


func setup(spot: Vector2, player: Node2D, heals: float, seconds: float, wait: float) -> void:
	position = spot
	_player = player
	_heals = heals
	_left = seconds
	_wait = wait


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
	queue_redraw()
	if not _eaten and _time > 0.2 and global_position.distance_to(_player.global_position) <= REACH and _player.vitals.health < _player.vitals.max_health:
		_eaten = true
		_left = _wait
		_player.vitals.heal(_heals)
		Feel.sound("block", 1.8)
		Feel.found(_player, "+%d" % roundi(_heals), GREEN)


func _draw() -> void:
	if _eaten:
		return
	var size := minf(_time / 0.15, 1.0) * minf(_left / FADE_SECONDS, 1.0)
	draw_texture_rect(LIGHT, Rect2(-Vector2.ONE * 22.0 * size, Vector2.ONE * 44.0 * size), false, GLOW)
	var there := ART.get_size() * size
	draw_texture_rect(ART, Rect2(Vector2(0, 6.0 + 1.5 * sin(_time * 4.0)) - there * Vector2(0.5, 1.0), there), false)
