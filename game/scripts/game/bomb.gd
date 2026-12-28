extends Node2D
## Flies over everything in an arc to a marked spot, then explodes there.
## This node sits at the spot the whole time. Only the sprite moves.

const SwingMarker := preload("res://scripts/game/swing_marker.gd")
const ARC := 52.0  # pixels
const BLAST_SHOWN := 0.18
const TARGET_COLOR := Color(1.0, 0.85, 0.4, 0.25)
const BLAST_COLOR := Color(1.0, 0.5, 0.15, 0.3)
const Feel := preload("res://scripts/game/feel.gd")
const BOOM_RADIUS := 35.0  # of the picture

var _from: Vector2  # from the target
var _seconds: float
var _explode: Callable
var _time := 0.0
var _landed := false


## Call before adding the bomb to the tree. Set the position to where it should land.
func setup(from: Vector2, seconds: float, radius: float, explode: Callable) -> void:
	_from = from - position
	_seconds = seconds
	_explode = explode
	var marker: SwingMarker = $Marker
	marker.radius = radius
	marker.color = TARGET_COLOR
	$Sprite.position = _from


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	var share := minf(_time / _seconds, 1.0)
	$Sprite.position = _from.lerp(Vector2.ZERO, share) + Vector2.UP * sin(share * PI) * ARC
	$Sprite.rotation += 10.0 * delta
	if share >= 1.0 and not _landed:
		_landed = true
		$Sprite.visible = false
		$Marker.color = BLAST_COLOR
		Feel.effect("boom", self, Vector2.ZERO, Color.WHITE, 0.0, $Marker.radius / BOOM_RADIUS)
		_explode.call(global_position)
	if _time >= _seconds + BLAST_SHOWN:
		queue_free()
