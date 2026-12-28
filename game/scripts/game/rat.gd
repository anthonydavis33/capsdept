extends "res://scripts/game/lunger.gd"
## Snatches an ingredient from your bag and runs for a hole far away from you. Stop it before it
## gets there, and it drops what it took along with its own.

const HOLE_COLOR := Color(0.05, 0.03, 0.06)
const HOLE_EDGE := Color(1.0, 0.85, 0.4, 0.8)
const REACHED := 8.0

var _hole := Vector2.ZERO
var _loot := Sprite2D.new()


func _ready() -> void:
	super()
	_loot.position = Vector2(0, -50)
	_loot.scale = Vector2.ONE * 0.8
	add_child(_loot)


func _landed_on(victim: Node2D) -> void:
	if victim.take_hit(Hit.new(_damage)) <= 0.0:
		return  # dashed or blocked, so it got nothing
	carrying = steal.call()
	if carrying == "":
		return
	_loot.texture = Data.icon(carrying)
	_hole = far_spot.call()
	state = State.CHASE
	announced.emit("A rat took your %s!" % Data.item_name(carrying))


func _act(to_target: Vector2, delta: float) -> void:
	if carrying == "":
		super(to_target, delta)
		return
	queue_redraw()
	if global_position.distance_to(_hole) <= REACHED:
		announced.emit("The rat got away with your %s." % Data.item_name(carrying))
		left.emit()
		return
	velocity = global_position.direction_to(find_way.call(global_position, _hole)) * Data.pixels(_stats.run_speed)
	facing = velocity.normalized()


## Slips past other enemies with its loot.
func _make_room() -> void:
	super()
	if carrying != "":
		collision_mask &= ~ENEMY_LAYER


func _draw() -> void:
	if carrying != "":
		draw_circle(_hole - global_position, 12.0, HOLE_COLOR)
		draw_arc(_hole - global_position, 14.0, 0.0, TAU, 24, HOLE_EDGE, 2.0)
