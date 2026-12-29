extends Node2D
## A cake that looks like you, from the guardian of the Honey Cake. What hits it hits you too, as long
## as the honey between you holds. Walk away far enough, and it snaps.

const Fighter := preload("res://scripts/game/fighter.gd")
const Feel := preload("res://scripts/game/feel.gd")
const CAKE := Color(1.25, 0.92, 0.5)
const HONEY := Color(1.0, 0.72, 0.2)
const DARK := Color(0.45, 0.22, 0.04)
const TIGHT := Color(1.0, 0.35, 0.15)
const CHEST := Vector2(0, -16)

var prey: Fighter
var is_tied := true
var _rope: float
var _time := 0.0
var _sprite := Sprite2D.new()


func setup(spot: Vector2, who: Fighter, rope: float) -> void:
	position = spot
	prey = who
	_rope = rope
	for property: String in ["texture", "hframes", "vframes", "frame", "offset"]:
		_sprite.set(property, who.sprite.get(property))
	_sprite.self_modulate = CAKE
	add_child(_sprite)


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	_sprite.rotation = 0.06 * sin(_time * 9.0)
	queue_redraw()
	if is_tied and global_position.distance_to(prey.global_position) > _rope:
		is_tied = false
		Feel.sound("block", 1.6)


func _draw() -> void:
	if not is_tied:
		return
	var to := to_local(prey.global_position) + CHEST
	var tight := clampf(to.length() / _rope, 0.0, 1.0)
	var line := PackedVector2Array()
	for i in 13:
		var share := i / 12.0
		line.append(CHEST.lerp(to, share) + Vector2(0, 26.0 * (1.0 - tight) * sin(share * PI)))
	draw_polyline(line, DARK, 8.0 - 3.0 * tight)
	draw_polyline(line, HONEY.lerp(TIGHT, tight * tight), 5.0 - 3.0 * tight)
