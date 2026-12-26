extends "res://scripts/game/usable.gd"
## Someone eating in the kitchen. You can't play as them, but they have a tip.

const Fighter := preload("res://scripts/game/fighter.gd")
const BREATH_SECONDS := 0.6
const LOOKS: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(1, 0)]
const LOOK_SECONDS := 1.7

@export var picture: Texture2D
@export var title := ""
@export_multiline var tip := ""

var _time := randf() * 10.0


func _ready() -> void:
	$Sprite.texture = picture


func prompt() -> String:
	return "E: talk to " + title


func use() -> String:
	return "%s: %s" % [title, tip]


func _process(delta: float) -> void:
	_time += delta
	$Sprite.position.y = int(_time / BREATH_SECONDS) % 2
	$Sprite.frame = Fighter.direction_frame(LOOKS[int(_time / LOOK_SECONDS) % LOOKS.size()])
