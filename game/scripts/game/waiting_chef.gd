extends "res://scripts/game/usable.gd"
## A chef passing the time in the kitchen. Use one to play as them. Whoever you were goes back to
## their own place, and the place of the chef you're playing is empty.

const Fighter := preload("res://scripts/game/fighter.gd")

enum Pastime { DRINK, FLIP_PAN, JUGGLE }

const BREATH_SECONDS := 0.55
const BREATHS_SECONDS := 1.4  # with an animation
const LOOKS: Array[Vector2] = [Vector2(0, 1), Vector2(0, 1), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1)]
const LOOK_SECONDS := 1.3

@export var chef := "button"
@export var pastime := Pastime.DRINK
@export var at_table := true

var _time := randf() * 10.0

@onready var sprite: Sprite2D = $Sprite
@onready var prop: Sprite2D = $Prop
@onready var second_prop: Sprite2D = $SecondProp


func _ready() -> void:
	Fighter.dress(sprite, chef)
	if not at_table:
		$Table.queue_free()
	if pastime != Pastime.DRINK:
		prop.texture = Data.weapon_art(Data.chefs[chef].primary)
	second_prop.texture = prop.texture
	second_prop.visible = pastime == Pastime.JUGGLE


func _refresh() -> void:
	if pastime != Pastime.DRINK:
		prop.texture = Data.weapon_art(run.fitted("head", chef))
		second_prop.texture = prop.texture
	var here := run.chef != chef
	$Sprite.visible = here
	$Shadow.visible = here
	$Prop.visible = here
	$SecondProp.visible = here and pastime == Pastime.JUGGLE
	$Body/Shape.set_deferred("disabled", not here)


func prompt() -> String:
	return "" if run.chef == chef else "E: play as %s - %s" % [Data.chefs[chef].name, weapon_text(run.fitted("head", chef))]


func use() -> String:
	run.choose_chef(chef)
	return "You're now %s." % Data.chefs[chef].name


func _process(delta: float) -> void:
	_time += delta
	if not Data.moves.has(chef):
		sprite.position.y = int(_time / BREATH_SECONDS) % 2
	sprite.frame = Fighter.move_frame(chef, "idle", fmod(_time / BREATHS_SECONDS, 1.0), LOOKS[int(_time / LOOK_SECONDS) % LOOKS.size()])
	match pastime:
		Pastime.DRINK:
			# On the table most of the time, then up for a sip.
			var sip := clampf(sin(_time * 1.3) * 3.0 - 1.6, 0.0, 1.0)
			prop.position = Vector2(17, 10).lerp(Vector2(7, -5), sip)
			prop.rotation = -0.7 * sip
		Pastime.FLIP_PAN:
			prop.position = Vector2(29, -4 - 5.0 * maxf(sin(_time * 4.0), 0.0))
			prop.rotation = -0.35 * maxf(sin(_time * 4.0 + 0.6), 0.0)
		Pastime.JUGGLE:
			_toss(prop, _time)
			_toss(second_prop, _time + 0.5)


## Hand to hand in front of the chef, over the head.
func _toss(what: Sprite2D, time: float) -> void:
	var share := pingpong(time, 1.0)
	what.position = Vector2(lerpf(-20.0, 20.0, share), -4.0 - 40.0 * sin(share * PI))
	what.rotation = time * 9.0
